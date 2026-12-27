import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/session/chat_session_client.dart';

import '../../helpers/fake_dio_adapter.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:3000');

  ChatSessionClient createClient(
    FakeDioAdapter adapter, {
    String Function()? generateUid,
  }) {
    return ChatSessionClient(
      dio: createFakeDio(adapter),
      apiBaseUrl: baseUrl,
      generateUid: generateUid,
    );
  }

  test('セッションを作成して uid を返す', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(204));
    final client = createClient(adapter, generateUid: () => 'session-uid');

    final uid = await client.createSession(
      userUid: 'user-uid',
      initialMessage: 'こんにちは',
    );

    expect(uid, 'session-uid');
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.url, Uri.parse('http://localhost:3000/api/chat_session'));
    expect(request.headers['Authorization'], 'Bearer user-uid');
    expect(request.headers['Content-Type'], 'application/json');
    expect(jsonDecode(request.body), {
      'uid': 'session-uid',
      'label': 'mobile',
      'initialMessage': 'こんにちは',
    });
  });

  test('initialMessage が null なら null を送る', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(204));
    final client = createClient(adapter, generateUid: () => 'session-uid');

    await client.createSession(userUid: 'user-uid');

    expect(
      jsonDecode(adapter.requests.single.body)['initialMessage'],
      isNull,
    );
  });

  test('401 は UnauthorizedException を投げる', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(401));
    final client = createClient(adapter);

    await expectLater(
      client.createSession(userUid: 'bad-uid'),
      throwsA(isA<UnauthorizedException>()),
    );
  });

  test('204 以外はステータス付きの例外を投げる', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(500));
    final client = createClient(adapter);

    await expectLater(
      client.createSession(userUid: 'user-uid'),
      throwsA(
        isA<ChatSessionException>().having(
          (e) => e.message,
          'message',
          'セッションを作成できませんでした (500)',
        ),
      ),
    );
  });
}
