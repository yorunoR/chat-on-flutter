import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/app.dart';
import 'package:mobile/core/network/http_client.dart';
import 'package:mobile/features/auth/auth_controller.dart';
import 'package:mobile/features/chat/chat_socket_connector.dart';

import 'helpers/fake_auth_storage.dart';
import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_web_socket_channel.dart';

class TestEnv {
  TestEnv({
    required this.storage,
    required this.channels,
    required this.requests,
    required this.createSessionStatus,
  });

  final FakeAuthStorage storage;
  final List<FakeWebSocketChannel> channels;
  final List<RecordedRequest> requests;
  int createSessionStatus;
}

Future<TestEnv> pumpApp(
  WidgetTester tester, {
  String? savedUserUid,
  int createSessionStatus = 204,
}) async {
  final storage = FakeAuthStorage(userUid: savedUserUid);
  final channels = <FakeWebSocketChannel>[];
  final requests = <RecordedRequest>[];
  final env = TestEnv(
    storage: storage,
    channels: channels,
    requests: requests,
    createSessionStatus: createSessionStatus,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStorageProvider.overrideWithValue(storage),
        dioProvider.overrideWithValue(
          createFakeDio(
            FakeDioAdapter((request) async {
              requests.add(request);
              return fakeResponse(env.createSessionStatus);
            }),
          )..interceptors.add(AuthInterceptor(() => storage.userUid)),
        ),
        chatSocketConnectorProvider.overrideWithValue((sessionUid) {
          final channel = FakeWebSocketChannel();
          channels.add(channel);
          return channel;
        }),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
  return env;
}

Future<void> createSession(
  WidgetTester tester, {
  String? initialMessage,
}) async {
  if (initialMessage != null) {
    await tester.enterText(find.byType(TextField), initialMessage);
    await tester.pump();
  }
  await tester.tap(find.widgetWithText(FilledButton, '作成して開始'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ログインしてセッションを作成し、チャット画面に移動する', (tester) async {
    final env = await pumpApp(tester);

    expect(find.widgetWithText(FilledButton, 'ログイン'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'user-1');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'ログイン'));
    await tester.pumpAndSettle();

    expect(env.storage.userUid, 'user-1');
    expect(find.text('新しいセッション'), findsOneWidget);
    expect(find.text('user-1'), findsOneWidget);

    await createSession(tester, initialMessage: '最初の質問');

    expect(env.requests, hasLength(1));
    final request = env.requests.single;
    expect(request.method, 'POST');
    expect(request.url, Uri.parse('http://localhost:3000/api/chat_session'));
    expect(request.headers['Authorization'], 'Bearer user-1');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body['label'], 'mobile');
    expect(body['initialMessage'], '最初の質問');
    expect(body['uid'], isA<String>());

    expect(find.text('最初の質問'), findsOneWidget);
    expect(find.text('新しいセッション'), findsOneWidget);
  });

  testWidgets('保存済みの UID でセッション画面を開き、ログアウトできる', (tester) async {
    final env = await pumpApp(tester, savedUserUid: 'saved-uid');

    expect(find.text('新しいセッション'), findsOneWidget);
    expect(find.text('saved-uid'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'ログアウト'));
    await tester.pumpAndSettle();

    expect(env.storage.userUid, isNull);
    expect(find.widgetWithText(FilledButton, 'ログイン'), findsOneWidget);
  });

  testWidgets('セッション作成が 401 ならログアウトしてログイン画面に戻す', (tester) async {
    final env = await pumpApp(
      tester,
      savedUserUid: 'bad-uid',
      createSessionStatus: 401,
    );

    await createSession(tester);

    expect(env.storage.userUid, isNull);
    expect(find.widgetWithText(FilledButton, 'ログイン'), findsOneWidget);
    expect(find.text('ユーザー UID が正しくありません。もう一度ログインしてください'), findsOneWidget);
  });

  testWidgets('チャットの送信・ストリーミング・done・新しいセッションを扱う', (tester) async {
    final env = await pumpApp(tester, savedUserUid: 'user-1');
    await createSession(tester);

    expect(env.channels, isEmpty);

    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '送信'));
    await tester.pumpAndSettle();

    expect(env.channels, hasLength(1));
    final channel = env.channels.single;
    expect(channel.sent, ['こんにちは']);
    expect(find.text('こんにちは'), findsOneWidget);

    // 送信中はテキストを入力しても送信できない
    await tester.enterText(find.byType(TextField), '次の質問');
    await tester.pump();
    final sendingButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '送信'),
    );
    expect(sendingButton.onPressed, isNull);

    channel.addServerMessage({
      'message': {
        'agent': 'agent-a',
        'content': 'やあ',
        'stop': null,
        'cancel': false,
      },
    });
    await tester.pump();
    expect(find.textContaining('やあ', findRichText: true), findsOneWidget);

    channel.addServerMessage({
      'message': {
        'agent': 'agent-a',
        'content': '',
        'stop': true,
        'cancel': false,
      },
    });
    channel.addServerMessage({'done': true});
    await tester.pumpAndSettle();

    expect(channel.isClosed, true);
    expect(find.textContaining('やあ', findRichText: true), findsOneWidget);

    await tester.enterText(find.byType(TextField), '次の質問');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '送信'));
    await tester.pumpAndSettle();

    expect(env.channels, hasLength(2));
    expect(env.channels.last.sent, ['次の質問']);

    await tester.tap(find.widgetWithText(TextButton, '新しいセッション'));
    await tester.pumpAndSettle();
    expect(find.text('新しいセッション'), findsOneWidget);
    expect(find.text('作成して開始'), findsOneWidget);
  });

  testWidgets('タイムアウトしたらエラーを表示する', (tester) async {
    final env = await pumpApp(tester, savedUserUid: 'user-1');
    await createSession(tester);

    await tester.enterText(find.byType(TextField), '質問');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '送信'));
    await tester.pumpAndSettle();

    await env.channels.single.closeFromServer(code: 1000, reason: 'timeout');
    await tester.pumpAndSettle();

    expect(find.text('タイムアウトしました'), findsOneWidget);
  });

  testWidgets('Enter で送信し、Shift+Enter や IME 変換中は送信しない', (tester) async {
    final env = await pumpApp(tester, savedUserUid: 'user-1');
    await createSession(tester);

    final textField = find.byType(TextField);
    await tester.enterText(textField, '改行');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();

    expect(env.channels, isEmpty);
    expect(tester.widget<TextField>(textField).controller!.text, '改行');

    await tester.enterText(textField, '変換');
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '変換',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(env.channels, isEmpty);

    await tester.enterText(textField, 'Enterで送信');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(env.channels, hasLength(1));
    expect(env.channels.single.sent, ['Enterで送信']);
  });
}
