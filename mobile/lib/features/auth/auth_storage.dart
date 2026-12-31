import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthCredentials {
  const AuthCredentials({required this.token, required this.email});

  final String token;
  final String email;
}

abstract interface class AuthStorage {
  Future<AuthCredentials?> read();

  Future<void> write(AuthCredentials credentials);

  Future<void> clear();
}

class SecureAuthStorage implements AuthStorage {
  SecureAuthStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'authToken';
  static const _emailKey = 'authEmail';

  final FlutterSecureStorage _storage;

  @override
  Future<AuthCredentials?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final email = await _storage.read(key: _emailKey);
    if (token == null || email == null) return null;
    return AuthCredentials(token: token, email: email);
  }

  @override
  Future<void> write(AuthCredentials credentials) async {
    await _storage.write(key: _tokenKey, value: credentials.token);
    await _storage.write(key: _emailKey, value: credentials.email);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _emailKey);
  }
}
