import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'demo/demo_store.dart' show kDemoLoginEnabled;

/// One app-scoped instance serializes secure storage mutations.
class TokenStorage {
  static const _kAccessToken = 'snaf_access_token';
  static const _kRefreshToken = 'snaf_refresh_token';
  static const _kEmail = 'snaf_user_email';
  final FlutterSecureStorage _storage;
  Future<void> _tail = Future<void>.value();
  int _generation = 0;
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true));
  int get sessionGeneration => _generation;
  bool isCurrentSession(int generation) => generation == _generation;
  int beginSession() => ++_generation;
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }
  Future<void> _writeTokens(String access, String refresh) async {
    await _storage.write(key: _kAccessToken, value: access);
    await _storage.write(key: _kRefreshToken, value: refresh);
  }
  Future<void> saveTokens({required String accessToken, required String refreshToken}) {
    final generation = beginSession();
    return _serial(() async {
      if (isCurrentSession(generation)) await _writeTokens(accessToken, refreshToken);
    });
  }
  Future<bool> saveTokensForSession({required int expectedGeneration,
    required String accessToken, required String refreshToken, String? email}) =>
      _serial(() async {
        if (!isCurrentSession(expectedGeneration)) return false;
        await _writeTokens(accessToken, refreshToken);
        if (email != null) await _storage.write(key: _kEmail, value: email);
        return isCurrentSession(expectedGeneration);
      });
  Future<String?> _safeRead(String key) async {
    try { return await _storage.read(key: key); } catch (_) { return null; }
  }
  Future<String?> readAccessToken() => _serial(() => _safeRead(_kAccessToken));
  Future<String?> readRefreshToken() => _serial(() => _safeRead(_kRefreshToken));
  Future<String?> readUserEmail() => _serial(() => _safeRead(_kEmail));
  Future<void> saveEmail(String email) {
    final generation = sessionGeneration;
    return _serial(() async {
      if (isCurrentSession(generation)) await _storage.write(key: _kEmail, value: email);
    });
  }
  Future<void> _deleteAll() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kEmail);
  }
  Future<void> clear() {
    final generation = beginSession();
    return _serial(() async {
      if (isCurrentSession(generation)) await _deleteAll();
    });
  }
  Future<bool> clearForSession(int expectedGeneration) {
    if (!isCurrentSession(expectedGeneration)) return Future.value(false);
    final generation = beginSession();
    return _serial(() async {
      if (!isCurrentSession(generation)) return false;
      await _deleteAll();
      return isCurrentSession(generation);
    });
  }
  /// Invalidate immediately, then snapshot and clear before network revocation.
  Future<({String? accessToken, String? refreshToken})> snapshotAndClear() {
    beginSession();
    return _serial(() async {
      final access = await _safeRead(_kAccessToken);
      final refresh = await _safeRead(_kRefreshToken);
      await _deleteAll();
      return (accessToken: access, refreshToken: refresh);
    });
  }
  static const demoAccessToken = 'snaf-demo-access-token';
  Future<void> saveDemoSession(String email) async {
    final generation = beginSession();
    await saveTokensForSession(expectedGeneration: generation,
      accessToken: demoAccessToken, refreshToken: demoAccessToken, email: email);
  }
  Future<bool> isDemoSession() async =>
      kDemoLoginEnabled && await readAccessToken() == demoAccessToken;
  Future<bool> hasToken() async {
    final token = await readAccessToken();
    return token != null && token.isNotEmpty;
  }
  /// Local cache partition only; JWT claims are still authorized by the server.
  Future<String?> readAccountId() => _serial(() async {
    final token = await _safeRead(_kAccessToken);
    if (token == demoAccessToken && kDemoLoginEnabled) {
      final email = await _safeRead(_kEmail);
      return email == null ? null : 'demo:$email';
    }
    try {
      final parts = token?.split('.');
      if (parts == null || parts.length != 3) return null;
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final subject = payload is Map ? payload['sub'] : null;
      return subject is String && subject.isNotEmpty ? subject : null;
    } catch (_) { return null; }
  });
}
