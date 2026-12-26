import 'package:mobile/features/auth/auth_storage.dart';

class FakeAuthStorage implements AuthStorage {
  FakeAuthStorage({this.userUid});

  String? userUid;

  @override
  Future<String?> readUserUid() async => userUid;

  @override
  Future<void> writeUserUid(String uid) async {
    userUid = uid;
  }

  @override
  Future<void> clearUserUid() async {
    userUid = null;
  }
}
