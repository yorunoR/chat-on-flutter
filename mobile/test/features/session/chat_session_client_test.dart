import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/http_client.dart';
import 'package:mobile/features/session/chat_session_client.dart';

import '../../helpers/fake_dio_adapter.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:3000');

  ChatSessionClient createClient(
    FakeDioAdapter adapter, {
    String? userUid = 'user-uid',
    String Function()? generateUid,
  }) {
    final dio = createFakeDio(adapter, baseUrl: baseUrl.toString());
    dio.interceptors.add(AuthInterceptor(() => userUid));
    return ChatSessionClient(dio: dio, generateUid: generateUid);
  }

  test('セッションを作成して uid を返す', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(204));
    final client = createClient(adapter, generateUid: () => 'session-uid');

    final uid = await client.createSession(initialMessage: 'こんにちは');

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

    await client.createSession();

    expect(
      jsonDecode(adapter.requests.single.body)['initialMessage'],
      isNull,
    );
  });

  test('401 は UnauthorizedException を投げる', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(401));
    final client = createClient(adapter, userUid: 'bad-uid');

    await expectLater(
      client.createSession(),
      throwsA(isA<UnauthorizedException>()),
    );
  });

  test('204 以外はステータス付きの例外を投げる', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(500));
    final client = createClient(adapter);

    await expectLater(
      client.createSession(),
      throwsA(
        isA<ChatSessionException>().having(
          (e) => e.message,
          'message',
          'セッションを作成できませんでした (500)',
        ),
      ),
    );
  });

  test('userUid が null なら Authorization ヘッダーを付けない', () async {
    final adapter = FakeDioAdapter((req) async => fakeResponse(204));
    final client = createClient(adapter, userUid: null);

    await client.createSession();

    expect(
      adapter.requests.single.headers.containsKey('Authorization'),
      isFalse,
    );
  });

  test('タイムアウトはタイムアウトのメッセージで例外を投げる', () async {
    final adapter = FakeDioAdapter(
      (req) async => throw DioException(
        requestOptions: RequestOptions(path: '/api/chat_session'),
        type: DioExceptionType.receiveTimeout,
      ),
    );
    final client = createClient(adapter);

    await expectLater(
      client.createSession(),
      throwsA(
        isA<ChatSessionException>().having(
          (e) => e.message,
          'message',
          '通信がタイムアウトしました',
        ),
      ),
    );
  });
}
