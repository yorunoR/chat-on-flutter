import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/http_client.dart';
import 'package:mobile/features/auth/auth_controller.dart';
import 'package:mobile/features/chat/chat_controller.dart';
import 'package:mobile/features/chat/chat_socket_connector.dart';

import '../../helpers/fake_auth_storage.dart';
import '../../helpers/fake_dio_adapter.dart';
import '../../helpers/fake_web_socket_channel.dart';

void main() {
  Future<
    ({
      ProviderContainer container,
      List<String> uids,
      List<FakeWebSocketChannel> channels,
      FakeDioAdapter adapter,
      FakeAuthStorage storage,
    })
  >
  createEnv({
    String? initialMessage,
    FakeWebSocketChannel Function()? createChannel,
    String? token = 'token-1',
  }) async {
    final uids = <String>[];
    final channels = <FakeWebSocketChannel>[];
    final storage = FakeAuthStorage(token: token, email: 'user@example.com');
    final adapter = FakeDioAdapter((request) async {
      if (request.url.path == '/api/auth/logout') return fakeResponse(204);
      return fakeResponse(404);
    });
    final dio = createFakeDio(adapter)
      ..interceptors.add(AuthInterceptor(() => storage.token));
    final container = ProviderContainer.test(
      overrides: [
        authStorageProvider.overrideWithValue(storage),
        dioProvider.overrideWithValue(dio),
        chatSocketConnectorProvider.overrideWithValue((sessionUid) {
          uids.add(sessionUid);
          final channel = createChannel?.call() ?? FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        }),
      ],
    );
    await container.read(authControllerProvider.future);
    final provider = chatControllerProvider(
      ChatArgs(sessionUid: 'session-1', initialMessage: initialMessage),
    );
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    return (
      container: container,
      uids: uids,
      channels: channels,
      adapter: adapter,
      storage: storage,
    );
  }

  Map<String, dynamic> sentPayload(FakeWebSocketChannel channel) {
    return jsonDecode(channel.sent.single as String) as Map<String, dynamic>;
  }

  test('初期メッセージは最初の回答として表示する', () async {
    final env = await createEnv(initialMessage: '最初のメッセージ');
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1', initialMessage: '最初のメッセージ'),
    );

    final state = env.container.read(provider);

    expect(state.entries, hasLength(1));
    expect(state.entries.single.role, ChatRole.assistant);
    expect(state.entries.single.content, '最初のメッセージ');
    expect(state.entries.single.streaming, false);
  });

  test('送信するとトークンと質問を送り、ストリーミングを蓄積する', () async {
    final env = await createEnv(initialMessage: '最初');
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1', initialMessage: '最初'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('  質問  ');
    await pumpEventQueue();

    expect(env.uids, ['session-1']);
    expect(sentPayload(env.channels.single), {
      'token': 'token-1',
      'message': '質問',
    });
    expect(env.adapter.requests, isEmpty);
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
    final env = await createEnv();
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
    final env = await createEnv();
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
    expect(sentPayload(env.channels.last), {
      'token': 'token-1',
      'message': '2つ目',
    });
    state = env.container.read(provider);
    expect(state.sending, true);
  });

  test('送信中は次の質問を送らない', () async {
    final env = await createEnv();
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
    final env = await createEnv();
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
    final env = await createEnv();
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
    final env = await createEnv(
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
    expect(state.error, '接続できませんでした');
    expect(env.channels.single.isClosed, true);
  });

  test('ストリームのエラーでもエラーを表示する', () async {
    final env = await createEnv();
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
    expect(state.error, '接続できませんでした');
  });

  test('トークンがなければ接続せずエラーを表示する', () async {
    final env = await createEnv(token: null);
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, 'ログインの有効期限が切れました');
    expect(env.channels, isEmpty);
  });

  test('unauthorized で閉じられたらログアウトしてエラーを表示する', () async {
    final env = await createEnv();
    final provider = chatControllerProvider(
      const ChatArgs(sessionUid: 'session-1'),
    );
    final notifier = env.container.read(provider.notifier);

    notifier.send('質問');
    await pumpEventQueue();
    await env.channels.single.closeFromServer(
      code: 4401,
      reason: 'unauthorized',
    );
    await pumpEventQueue();

    final state = env.container.read(provider);
    expect(state.sending, false);
    expect(state.error, 'ログインの有効期限が切れました');
    expect(env.storage.token, isNull);
    expect(env.adapter.requests.single.url.path, '/api/auth/logout');
  });

  test('破棄すると接続を閉じる', () async {
    final env = await createEnv();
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
