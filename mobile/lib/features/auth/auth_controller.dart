import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_client.dart';
import 'auth_storage.dart';

class AuthState {
  const AuthState({this.token, this.email, this.error});

  final String? token;
  final String? email;
  final String? error;

  bool get isLoggedIn => token != null;
}

final authStorageProvider = Provider<AuthStorage>((ref) => SecureAuthStorage());

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final credentials = await ref.read(authStorageProvider).read();
    return AuthState(token: credentials?.token, email: credentials?.email);
  }

  Future<void> login({required String email, required String password}) {
    return _authenticate(email: email, password: password, register: false);
  }

  Future<void> register({required String email, required String password}) {
    return _authenticate(email: email, password: password, register: true);
  }

  Future<void> _authenticate({
    required String email,
    required String password,
    required bool register,
  }) async {
    final value = email.trim().toLowerCase();
    if (value.isEmpty || password.isEmpty) {
      state = const AsyncData(AuthState(error: 'メールアドレスとパスワードを入力してください'));
      return;
    }
    try {
      final client = ref.read(authClientProvider);
      final credentials = register
          ? await client.register(email: value, password: password)
          : await client.login(email: value, password: password);
      await ref.read(authStorageProvider).write(credentials);
      state = AsyncData(
        AuthState(token: credentials.token, email: credentials.email),
      );
    } on AuthException catch (e) {
      state = AsyncData(AuthState(error: e.message));
    }
  }

  void clearError() {
    final current = state.value;
    if (current?.error == null) return;
    state = AsyncData(AuthState(token: current?.token, email: current?.email));
  }

  Future<void> logout({String? error}) async {
    try {
      await ref.read(authClientProvider).logout();
    } catch (_) {
      // ローカルの認証情報は必ず消す
    } finally {
      await ref.read(authStorageProvider).clear();
      state = AsyncData(AuthState(error: error));
    }
  }
}
