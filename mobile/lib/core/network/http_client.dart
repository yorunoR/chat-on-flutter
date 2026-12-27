import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../config/app_config.dart';

const _timeout = Duration(seconds: 10);

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl.toString(),
      connectTimeout: _timeout,
      receiveTimeout: _timeout,
      sendTimeout: _timeout,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      () => ref.read(authControllerProvider).value?.userUid,
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._getUserUid);

  final String? Function() _getUserUid;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final userUid = _getUserUid();
    if (userUid != null && !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $userUid';
    }
    handler.next(options);
  }
}

String describeDioException(DioException error, {required String fallback}) {
  return switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => '通信がタイムアウトしました',
    DioExceptionType.connectionError => 'サーバーに接続できませんでした',
    _ => fallback,
  };
}
