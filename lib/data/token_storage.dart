import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'demo/demo_store.dart' show kDemoLoginEnabled;

// ── Token storage (flutter_secure_storage backed) ─────────────────────────────
// Lưu JWT trong keychain / keystore. Dùng MỘT instance cho cả app (provider).
//
// Hai cơ chế chống race:
// - Mọi thao tác đọc/ghi chạy tuần tự qua [_serial], không bao giờ chồng nhau.
// - "Session generation": mỗi lần đăng nhập/đăng xuất/xoá token tăng 1. Thao
//   tác bắt đầu ở generation cũ (vd refresh đang bay lúc user đăng xuất) sẽ
//   không được ghi đè phiên mới.

class TokenStorage {
  static const _kAccessToken = 'snaf_access_token';
  static const _kRefreshToken = 'snaf_refresh_token';
  static const _kEmail = 'snaf_user_email';

  /// Token giả lưu khi đăng nhập tài khoản demo (xem data/demo/demo_store.dart).
  static const demoAccessToken = 'snaf-demo-access-token';

  // Không truyền AndroidOptions: bản 10 bỏ encryptedSharedPreferences và tự
  // chuyển dữ liệu cũ sang cipher mới ở lần đọc đầu (migrateOnAlgorithmChange
  // mặc định true), user cũ không bị đăng xuất.
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  Future<void> _tail = Future<void>.value();
  int _generation = 0;

  // ── Session generation ──────────────────────────────────────────────────────

  int get sessionGeneration => _generation;

  bool isCurrentSession(int generation) => generation == _generation;

  /// Mở phiên mới — mọi thao tác thuộc generation trước bị vô hiệu ngay lập tức.
  int beginSession() => ++_generation;

  /// Xếp hàng [action] sau thao tác trước; lỗi của thao tác này không chặn hàng đợi.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  // ── Ghi ─────────────────────────────────────────────────────────────────────

  /// Lưu token như một phiên mới (vô hiệu mọi thao tác đang dở của phiên cũ).
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) {
    final generation = beginSession();
    return _serial(() async {
      if (isCurrentSession(generation)) {
        await _writeTokens(accessToken, refreshToken);
      }
    });
  }

  /// Lưu token cho phiên [expectedGeneration] (đăng nhập, refresh).
  ///
  /// Trả false nếu phiên đã đổi trước hoặc trong lúc ghi — caller phải coi như
  /// không đăng nhập được.
  Future<bool> saveTokensForSession({
    required int expectedGeneration,
    required String accessToken,
    required String refreshToken,
    String? email,
  }) {
    return _serial(() async {
      if (!isCurrentSession(expectedGeneration)) return false;
      await _writeTokens(accessToken, refreshToken);
      if (email != null) await _storage.write(key: _kEmail, value: email);
      return isCurrentSession(expectedGeneration);
    });
  }

  /// Lưu email user (backend chỉ trả token nên email lấy từ form đăng nhập).
  Future<void> saveEmail(String email) {
    final generation = sessionGeneration;
    return _serial(() async {
      if (isCurrentSession(generation)) {
        await _storage.write(key: _kEmail, value: email);
      }
    });
  }

  /// Lưu phiên demo: token giả + email hiển thị ở profile.
  Future<void> saveDemoSession(String email) async {
    final generation = beginSession();
    await saveTokensForSession(
      expectedGeneration: generation,
      accessToken: demoAccessToken,
      refreshToken: demoAccessToken,
      email: email,
    );
  }

  // ── Đọc ─────────────────────────────────────────────────────────────────────

  Future<String?> readAccessToken() => _serial(() => _safeRead(_kAccessToken));

  Future<String?> readRefreshToken() => _serial(() => _safeRead(_kRefreshToken));

  Future<String?> readUserEmail() => _serial(() => _safeRead(_kEmail));

  /// true khi token đang lưu là của tài khoản demo và build cho phép demo.
  Future<bool> isDemoSession() async =>
      kDemoLoginEnabled && await readAccessToken() == demoAccessToken;

  /// Có access token hay không (không kiểm tra hạn).
  Future<bool> hasToken() async {
    final token = await readAccessToken();
    return token != null && token.isNotEmpty;
  }

  /// `sub` của access token — chỉ để phân vùng dữ liệu cục bộ theo tài khoản
  /// (vd đơn thanh toán đang chờ), quyền vẫn do server kiểm.
  Future<String?> readAccountId() => _serial(() async {
        final token = await _safeRead(_kAccessToken);
        if (token == demoAccessToken && kDemoLoginEnabled) {
          final email = await _safeRead(_kEmail);
          return email == null ? null : 'demo:$email';
        }
        return _jwtSubject(token);
      });

  // ── Xoá ─────────────────────────────────────────────────────────────────────

  /// Xoá token + email và mở phiên mới (đăng xuất, đăng nhập lại).
  Future<void> clear() {
    final generation = beginSession();
    return _serial(() async {
      if (isCurrentSession(generation)) await _deleteAll();
    });
  }

  /// Chỉ xoá nếu [expectedGeneration] vẫn là phiên hiện tại (refresh bị từ chối).
  ///
  /// Trả true nếu đã xoá và không có phiên mới nào chen vào trong lúc xoá.
  Future<bool> clearForSession(int expectedGeneration) {
    if (!isCurrentSession(expectedGeneration)) return Future.value(false);
    final generation = beginSession();
    return _serial(() async {
      if (!isCurrentSession(generation)) return false;
      await _deleteAll();
      return isCurrentSession(generation);
    });
  }

  /// Vô hiệu phiên ngay, rồi đọc token (để gửi revoke lên server) và xoá.
  Future<({String? accessToken, String? refreshToken})> snapshotAndClear() {
    beginSession();
    return _serial(() async {
      final access = await _safeRead(_kAccessToken);
      final refresh = await _safeRead(_kRefreshToken);
      await _deleteAll();
      return (accessToken: access, refreshToken: refresh);
    });
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  Future<void> _writeTokens(String access, String refresh) async {
    // Ghi TUẦN TỰ (không song song) vào secure storage.
    await _storage.write(key: _kAccessToken, value: access);
    await _storage.write(key: _kRefreshToken, value: refresh);
  }

  Future<void> _deleteAll() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kEmail);
  }

  /// Đọc an toàn: không giải mã được thì coi như chưa có.
  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  static String? _jwtSubject(String? token) {
    try {
      final parts = token?.split('.');
      if (parts == null || parts.length != 3) return null;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final subject = payload is Map ? payload['sub'] : null;
      return subject is String && subject.isNotEmpty ? subject : null;
    } catch (_) {
      return null;
    }
  }
}
