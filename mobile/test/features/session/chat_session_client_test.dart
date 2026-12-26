import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/features/session/chat_session_client.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:3000');

  ChatSessionClient createClient(
    MockClient mockClient, {
    String Function()? generateUid,
  }) {
    return ChatSessionClient(
      httpClient: mockClient,
      apiBaseUrl: baseUrl,
      generateUid: generateUid,
    );
  }

  test('セッションを作成して uid を返す', () async {
    late http.Request request;
    final client = createClient(
      MockClient((req) async {
        request = req;
        return http.Response('', 204);
      }),
      generateUid: () => 'session-uid',
    );

    final uid = await client.createSession(
      userUid: 'user-uid',
      initialMessage: 'こんにちは',
    );

    expect(uid, 'session-uid');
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
    late http.Request request;
    final client = createClient(
      MockClient((req) async {
        request = req;
        return http.Response('', 204);
      }),
      generateUid: () => 'session-uid',
    );

    await client.createSession(userUid: 'user-uid');

    expect(jsonDecode(request.body)['initialMessage'], isNull);
  });

  test('401 は UnauthorizedException を投げる', () async {
    final client = createClient(
      MockClient((req) async => http.Response('', 401)),
    );

    await expectLater(
      client.createSession(userUid: 'bad-uid'),
      throwsA(isA<UnauthorizedException>()),
    );
  });

  test('204 以外はステータス付きの例外を投げる', () async {
    final client = createClient(
      MockClient((req) async => http.Response('', 500)),
    );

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
