import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AuthStorage {
  Future<String?> readUserUid();

  Future<void> writeUserUid(String uid);

  Future<void> clearUserUid();
}

class SharedPreferencesAuthStorage implements AuthStorage {
  static const _userUidKey = 'userUid';

  @override
  Future<String?> readUserUid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userUidKey);
  }

  @override
  Future<void> writeUserUid(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userUidKey, uid);
  }

  @override
  Future<void> clearUserUid() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userUidKey);
  }
}
