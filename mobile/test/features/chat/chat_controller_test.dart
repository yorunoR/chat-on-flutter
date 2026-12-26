import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/chat/chat_controller.dart';
import 'package:mobile/features/chat/chat_socket_connector.dart';

import '../../helpers/fake_web_socket_channel.dart';

void main() {
  ({
    ProviderContainer container,
    List<String> uids,
    List<FakeWebSocketChannel> channels,
  })
  createEnv({
    String? initialMessage,
    FakeWebSocketChannel Function()? createChannel,
  }) {
    final uids = <String>[];
    final channels = <FakeWebSocketChannel>[];
    final container = ProviderContainer.test(
      overrides: [
        chatSocketConnectorProvider.overrideWithValue((sessionUid) {
          uids.add(sessionUid);
          final channel = createChannel?.call() ?? FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        }),
      ],
    );
    final provider = chatControllerProvider(
      ChatArgs(sessionUid: 'session-1', initialMessage: initialMessage),
    );
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    return (container: container, uids: uids, channels: channels);
  }

  test('初期メッセージは最初の回答として表示する', () {
    final env = createEnv(initialMessage: '最初のメッセージ');
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1', initialMessage: '最初のメッセージ'),
    );

    final state = env.container.read(provider);

    expect(state.entries, hasLength(1));
    expect(state.entries.single.role, ChatRole.assistant);
    expect(state.entries.single.content, '最初のメッセージ');
    expect(state.entries.single.streaming, false);
  });

  test('送信すると接続してテキストを送り、ストリーミングを蓄積する', () async {
    final env = createEnv(initialMessage: '最初');
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1', initialMessage: '最初'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('  質問  ');
    await pumpEventQueue();

    expect(env.uids, ['session-1']);
    expect(env.channels.single.sent, ['質問']);
    var state = env.container.read(provider);
    expect(state.sending, true);
    expect(state.entries.map((e) => e.content).toList(), ['最初', '質問']);

    final channel = env.channels.single;
    channel.addServerMessage({
      'message': {
        'agent': 'agent-a',
        'content': 'こん',
        'stop': null,
        'cancel': false,
      },
    });
    await pumpEventQueue();
    state = env.container.read(provider);
    expect(state.entries.last.role, ChatRole.assistant);
    expect(state.entries.last.agent, 'agent-a');
    expect(state.entries.last.content, 'こん');
    expect(state.entries.last.streaming, true);

    channel.addServerMessage({
      'message': {
        'agent': 'agent-a',
        'content': 'にちは',
        'stop': null,
        'cancel': false,
      },
    });
    await pumpEventQueue();
    state = env.container.read(provider);
    expect(state.entries.last.content, 'こんにちは');
    expect(state.entries.last.streaming, true);

    channel.addServerMessage({
      'message': {
        'agent': 'agent-a',
        'content': '',
        'stop': true,
        'cancel': false,
      },
    });
    await pumpEventQueue();
    state = env.container.read(provider);
    expect(state.entries.last.content, 'こんにちは');
    expect(state.entries.last.streaming, false);
  });

  test('stop で回答を区切り、次の回答は新しい吹き出しにする', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();
    final channel = env.channels.single;

    channel.addServerMessage({
      'message': {'agent': 'agent-a', 'content': '1つ目', 'stop': null},
    });
    channel.addServerMessage({
      'message': {'agent': 'agent-a', 'content': '', 'stop': true},
    });
    channel.addServerMessage({
      'message': {'agent': 'agent-b', 'content': '2つ目', 'stop': true},
    });
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.entries.map((e) => e.role).toList(), [
      ChatRole.user,
      ChatRole.assistant,
      ChatRole.assistant,
    ]);
    expect(state.entries[1].agent, 'agent-a');
    expect(state.entries[1].content, '1つ目');
    expect(state.entries[1].streaming, false);
    expect(state.entries[2].agent, 'agent-b');
    expect(state.entries[2].content, '2つ目');
    expect(state.entries[2].streaming, false);
  });

  test('done で接続を閉じて次の質問を送れる', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('1つ目');
    await pumpEventQueue();
    final first = env.channels.single;
    first.addServerMessage({
      'message': {'agent': 'agent-a', 'content': '回答', 'stop': null},
    });
    first.addServerMessage({'done': true});
    await pumpEventQueue();

    var state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, isNull);
    expect(state.entries.last.streaming, false);
    expect(first.isClosed, true);

    notifier.send('2つ目');
    await pumpEventQueue();
    expect(env.channels, hasLength(2));
    expect(env.channels.last.sent, ['2つ目']);
    state = env.container.read(provider);
    expect(state.sending, true);
  });

  test('送信中は次の質問を送らない', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('1つ目');
    await pumpEventQueue();
    notifier.send('2つ目');
    await pumpEventQueue();

    expect(env.uids, hasLength(1));
    final state = env.container.read(provider);
    expect(state.entries.map((e) => e.content).toList(), ['1つ目']);
  });

  test('タイムアウトで閉じられたらエラーを表示する', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();
    final channel = env.channels.single;
    channel.addServerMessage({
      'message': {'agent': 'agent-a', 'content': '途中', 'stop': null},
    });
    await pumpEventQueue();
    await channel.closeFromServer(code: 1000, reason: 'timeout');
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, 'タイムアウトしました');
    expect(state.entries.last.content, '途中');
    expect(state.entries.last.streaming, false);
  });

  test('想定外の切断は close code 付きのエラーを表示する', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();
    await env.channels.single.closeFromServer(code: 1011);
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, '接続が切れました (code=1011)');
  });

  test('接続できない場合はエラーを表示する', () async {
    final env = createEnv(
      createChannel: () =>
          FakeWebSocketChannel(readyError: Exception('connection failed')),
    );
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, '接続できませんでした (セッション UID を確認してください)');
    expect(env.channels.single.isClosed, true);
  });

  test('ストリームのエラーでもエラーを表示する', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();
    env.channels.single.emitError(Exception('broken'));
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, '接続できませんでした (セッション UID を確認してください)');
  });

  test('破棄すると接続を閉じる', () async {
    final env = createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );

    env.container.read(provider.notifier).send('質問');
    await pumpEventQueue();
    final channel = env.channels.single;

    env.container.dispose();
    await pumpEventQueue();

    expect(channel.isClosed, true);
  });
}
