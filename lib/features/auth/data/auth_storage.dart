import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthStorage {
  AuthStorage()
    : _storage = const FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
      );

  final FlutterSecureStorage _storage;
  static const _keyToken = 'quran_app_jwt';

  /// Separate JWT for the Quran Learning module only (does not replace [main] app session).
  static const _keyQuranLearningToken = 'quran_learning_jwt';

  /// Session-only Quran Learning JWT (cleared on next cold start). Used when "Stay logged in" is off.
  static const _keyQuranLearningEphemeral = 'quran_learning_jwt_ephemeral';

  /// `"1"` / `"0"` — when absent, callers treat as "stay logged in" for backwards compatibility.
  static const _keyQuranLearningStayLoggedIn = 'quran_learning_stay_logged_in';

  Future<void> saveToken(String token) async {
    await _storage.write(key: _keyToken, value: token);
  }

  Future<String?> getToken() async {
    return _storage.read(key: _keyToken);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: _keyToken);
  }

  Future<void> saveQuranLearningToken(String token) async {
    await _storage.write(key: _keyQuranLearningToken, value: token);
  }

  Future<String?> getQuranLearningToken() async {
    return _storage.read(key: _keyQuranLearningToken);
  }

  Future<void> deleteQuranLearningToken() async {
    await _storage.delete(key: _keyQuranLearningToken);
  }

  Future<void> saveQuranLearningEphemeralToken(String token) async {
    await _storage.write(key: _keyQuranLearningEphemeral, value: token);
  }

  Future<String?> getQuranLearningEphemeralToken() async {
    return _storage.read(key: _keyQuranLearningEphemeral);
  }

  Future<void> deleteQuranLearningEphemeralToken() async {
    await _storage.delete(key: _keyQuranLearningEphemeral);
  }

  /// Persistent token first, then session token (same process, "stay logged in" off).
  Future<String?> getAnyQuranLearningToken() async {
    final p = await getQuranLearningToken();
    if (p != null && p.isNotEmpty) return p;
    final e = await getQuranLearningEphemeralToken();
    if (e != null && e.isNotEmpty) return e;
    return null;
  }

  Future<void> clearAllQuranLearningTokens() async {
    await deleteQuranLearningToken();
    await deleteQuranLearningEphemeralToken();
  }

  Future<void> saveQuranLearningStayLoggedIn(bool value) async {
    await _storage.write(
      key: _keyQuranLearningStayLoggedIn,
      value: value ? '1' : '0',
    );
  }

  /// `null` if never set (treat as stay logged in for existing installs).
  Future<bool?> getQuranLearningStayLoggedIn() async {
    final s = await _storage.read(key: _keyQuranLearningStayLoggedIn);
    if (s == null || s.isEmpty) return null;
    return s == '1';
  }
}
