import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_storage.dart';

class AuthState {
  const AuthState({this.userUid, this.error});

  final String? userUid;
  final String? error;
}

final authStorageProvider = Provider<AuthStorage>(
  (ref) => SharedPreferencesAuthStorage(),
);

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final uid = await ref.read(authStorageProvider).readUserUid();
    return AuthState(userUid: uid);
  }

  Future<void> login(String uid) async {
    final value = uid.trim();
    if (value.isEmpty) return;
    await ref.read(authStorageProvider).writeUserUid(value);
    state = AsyncData(AuthState(userUid: value));
  }

  Future<void> logout({String? error}) async {
    await ref.read(authStorageProvider).clearUserUid();
    state = AsyncData(AuthState(error: error));
  }
}
