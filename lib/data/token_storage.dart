import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'demo/demo_store.dart' show kDemoLoginEnabled;

// ── Token storage (flutter_secure_storage backed) ─────────────────────────────
// Stores JWT tokens securely on the device keychain / keystore.
// All methods are safe to call from any isolate context.

class TokenStorage {
  static const _kAccessToken = 'snaf_access_token';
  static const _kRefreshToken = 'snaf_refresh_token';
  static const _kEmail = 'snaf_user_email';

  // Re-use a single FlutterSecureStorage instance across calls.
  final FlutterSecureStorage _storage;

  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  /// Persist both tokens after a successful login or token refresh.
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    // Ghi TUẦN TỰ: trên web, lần ghi đầu tiên sinh khoá mã hoá; ghi song song
    // sẽ sinh 2 khoá, khoá sau đè khoá trước → giá trị ghi trước không giải mã
    // được nữa (request treo, không logout được).
    await _storage.write(key: _kAccessToken, value: accessToken);
    await _storage.write(key: _kRefreshToken, value: refreshToken);
  }

  /// Đọc an toàn: giá trị hỏng/không giải mã được thì xoá và coi như chưa có.
  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      try {
        await _storage.delete(key: key);
      } catch (_) {}
      return null;
    }
  }

  /// Read the stored access token; returns null if none is saved.
  Future<String?> readAccessToken() => _safeRead(_kAccessToken);

  /// Read the stored refresh token; returns null if none is saved.
  Future<String?> readRefreshToken() => _safeRead(_kRefreshToken);

  /// Persist the logged-in user's email (backend only returns tokens, so the
  /// email is taken from the login form and cached for display on the profile).
  Future<void> saveEmail(String email) =>
      _storage.write(key: _kEmail, value: email);

  /// Read the stored user email; returns null if none is saved.
  Future<String?> readUserEmail() => _safeRead(_kEmail);

  /// Erase tokens + cached email (e.g. on logout or when refresh fails).
  Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: _kAccessToken),
      _storage.delete(key: _kRefreshToken),
      _storage.delete(key: _kEmail),
    ]);
  }

  /// Token giả lưu khi đăng nhập tài khoản demo (xem data/demo/demo_store.dart).
  static const demoAccessToken = 'snaf-demo-access-token';

  /// Lưu phiên demo: token giả (để isAuthenticated/khởi động lại vẫn giữ đăng
  /// nhập) + email hiển thị ở profile.
  Future<void> saveDemoSession(String email) async {
    await saveTokens(
        accessToken: demoAccessToken, refreshToken: demoAccessToken);
    await saveEmail(email);
  }

  /// true khi token đang lưu là của tài khoản demo và build cho phép demo.
  /// Build tắt demo mà còn token cũ → coi như phiên thường; request đầu tiên
  /// bị 401 → refresh thất bại → tự đăng xuất.
  Future<bool> isDemoSession() async =>
      kDemoLoginEnabled && await readAccessToken() == demoAccessToken;

  /// Returns true when an access token is present (does not validate expiry).
  Future<bool> hasToken() async {
    final token = await readAccessToken();
    return token != null && token.isNotEmpty;
  }
}
