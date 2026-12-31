import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/http_client.dart';
import 'auth_storage.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthClient {
  AuthClient({required this.dio});

  final Dio dio;

  Future<AuthCredentials> login({
    required String email,
    required String password,
  }) {
    return _authenticate('/api/auth/login', email: email, password: password);
  }

  Future<AuthCredentials> register({
    required String email,
    required String password,
  }) {
    return _authenticate(
      '/api/auth/register',
      email: email,
      password: password,
    );
  }

  Future<AuthCredentials> _authenticate(
    String path, {
    required String email,
    required String password,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        path,
        options: Options(validateStatus: (_) => true),
        data: jsonEncode({'email': email, 'password': password}),
      );
      final status = response.statusCode ?? 0;
      if (status == 200 || status == 201) {
        final map = _decodeObject(response.data);
        final token = map?['token'];
        final user = map?['user'];
        final userEmail = user is Map<String, dynamic> ? user['email'] : null;
        if (token is! String || userEmail is! String) {
          throw const AuthException('サーバーの応答が正しくありません');
        }
        return AuthCredentials(token: token, email: userEmail);
      }
      if (status == 401) {
        throw const AuthException('メールアドレスまたはパスワードが正しくありません');
      }
      if (status == 409) {
        throw const AuthException('このメールアドレスは既に登録されています');
      }
      if (status == 400) {
        throw const AuthException('メールアドレスとパスワードを確認してください');
      }
      throw AuthException('認証に失敗しました ($status)');
    } on DioException catch (e) {
      throw AuthException(describeDioException(e, fallback: '認証に失敗しました'));
    }
  }

  Future<void> logout() async {
    try {
      await dio.post<dynamic>(
        '/api/auth/logout',
        options: Options(validateStatus: (_) => true),
      );
    } on DioException {
      // ローカルの認証情報は必ず消すため、通信エラーは無視する
    }
  }
}

Map<String, dynamic>? _decodeObject(dynamic data) {
  if (data is Map<String, dynamic>) return data;
  if (data is! String) return null;
  try {
    final decoded = jsonDecode(data);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

final authClientProvider = Provider<AuthClient>((ref) {
  return AuthClient(dio: ref.watch(dioProvider));
});
