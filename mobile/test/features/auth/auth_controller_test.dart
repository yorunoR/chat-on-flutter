import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/http_client.dart';
import 'package:mobile/features/auth/auth_controller.dart';

import '../../helpers/fake_auth_storage.dart';
import '../../helpers/fake_dio_adapter.dart';

void main() {
  ProviderContainer createContainer(
    FakeAuthStorage storage,
    FakeDioAdapter adapter,
  ) {
    final dio = createFakeDio(adapter)
      ..interceptors.add(AuthInterceptor(() => storage.token));
    return ProviderContainer.test(
      overrides: [
        authStorageProvider.overrideWithValue(storage),
        dioProvider.overrideWithValue(dio),
      ],
    );
  }

  FakeDioAdapter jsonAdapter(int statusCode, Map<String, dynamic> body) {
    return FakeDioAdapter((request) async {
      return fakeResponse(statusCode, jsonEncode(body));
    });
  }

  test('保存済みの認証情報を読み込む', () async {
    final storage = FakeAuthStorage(
      token: 'saved-token',
      email: 'saved@example.com',
    );
    final container = createContainer(
      storage,
      FakeDioAdapter((_) async {
        return fakeResponse(204);
      }),
    );

    final state = await container.read(authControllerProvider.future);

    expect(state.token, 'saved-token');
    expect(state.email, 'saved@example.com');
    expect(state.error, isNull);
    expect(state.isLoggedIn, true);
  });

  test('login はトークンを保存して状態に反映する', () async {
    final storage = FakeAuthStorage();
    final adapter = jsonAdapter(200, {
      'token': 'token-1',
      'user': {'email': 'user@example.com'},
    });
    final container = createContainer(storage, adapter);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .login(email: '  User@Example.com  ', password: 'password123');

    expect(storage.token, 'token-1');
    expect(storage.email, 'user@example.com');
    final request = adapter.requests.single;
    expect(request.url.path, '/api/auth/login');
    expect(jsonDecode(request.body), {
      'email': 'user@example.com',
      'password': 'password123',
    });
    final state = container.read(authControllerProvider).requireValue;
    expect(state.token, 'token-1');
    expect(state.email, 'user@example.com');
    expect(state.error, isNull);
  });

  test('register はトークンを保存して状態に反映する', () async {
    final storage = FakeAuthStorage();
    final adapter = jsonAdapter(201, {
      'token': 'token-2',
      'user': {'email': 'new@example.com'},
    });
    final container = createContainer(storage, adapter);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'password123');

    expect(adapter.requests.single.url.path, '/api/auth/register');
    expect(storage.token, 'token-2');
    final state = container.read(authControllerProvider).requireValue;
    expect(state.token, 'token-2');
    expect(state.email, 'new@example.com');
  });

  test('認証に失敗したらエラーを保持しトークンを保存しない', () async {
    final storage = FakeAuthStorage();
    final container = createContainer(storage, jsonAdapter(401, {}));
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'user@example.com', password: 'wrong');

    expect(storage.token, isNull);
    final state = container.read(authControllerProvider).requireValue;
    expect(state.token, isNull);
    expect(state.error, 'メールアドレスまたはパスワードが正しくありません');
  });

  test('空の入力では認証しない', () async {
    final storage = FakeAuthStorage();
    final adapter = FakeDioAdapter((_) async => fakeResponse(200));
    final container = createContainer(storage, adapter);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .login(email: '   ', password: 'password123');

    expect(adapter.requests, isEmpty);
    final state = container.read(authControllerProvider).requireValue;
    expect(state.token, isNull);
    expect(state.error, 'メールアドレスとパスワードを入力してください');
  });

  test('logout は認証情報を消してエラーを保持する', () async {
    final storage = FakeAuthStorage(
      token: 'saved-token',
      email: 'saved@example.com',
    );
    final adapter = FakeDioAdapter((_) async => fakeResponse(204));
    final container = createContainer(storage, adapter);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .logout(error: 'もう一度ログインしてください');

    expect(adapter.requests.single.url.path, '/api/auth/logout');
    expect(storage.token, isNull);
    expect(storage.email, isNull);
    final state = container.read(authControllerProvider).requireValue;
    expect(state.token, isNull);
    expect(state.error, 'もう一度ログインしてください');
  });

  test('logout は通信に失敗してもローカルの認証情報を消す', () async {
    final storage = FakeAuthStorage(
      token: 'saved-token',
      email: 'saved@example.com',
    );
    final adapter = FakeDioAdapter((_) async {
      throw DioException(
        requestOptions: RequestOptions(path: '/api/auth/logout'),
        type: DioExceptionType.connectionError,
      );
    });
    final container = createContainer(storage, adapter);
    await container.read(authControllerProvider.future);

    await container.read(authControllerProvider.notifier).logout();

    expect(storage.token, isNull);
    expect(container.read(authControllerProvider).requireValue.token, isNull);
  });

  test('clearError はエラーだけを消す', () async {
    final storage = FakeAuthStorage();
    final container = createContainer(storage, jsonAdapter(401, {}));
    await container.read(authControllerProvider.future);
    await container
        .read(authControllerProvider.notifier)
        .login(email: 'user@example.com', password: 'wrong');

    container.read(authControllerProvider.notifier).clearError();

    final state = container.read(authControllerProvider).requireValue;
    expect(state.error, isNull);
    expect(state.token, isNull);
  });
}
