import 'package:mobile/features/auth/auth_storage.dart';

class FakeAuthStorage implements AuthStorage {
  FakeAuthStorage({this.token, this.email});

  String? token;
  String? email;

  @override
  Future<AuthCredentials?> read() async {
    final currentToken = token;
    final currentEmail = email;
    if (currentToken == null || currentEmail == null) return null;
    return AuthCredentials(token: currentToken, email: currentEmail);
  }

  @override
  Future<void> write(AuthCredentials credentials) async {
    token = credentials.token;
    email = credentials.email;
  }

  @override
  Future<void> clear() async {
    token = null;
    email = null;
  }
}
