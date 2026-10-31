import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/billing.dart';

/// Lưu đơn thanh toán đang chờ để khôi phục khi app bị
/// kill giữa chừng (GoRouter `extra` bị mất). Mọi lỗi storage đều
/// bị nuốt — đây chỉ là tiện ích, không được làm hỏng luồng thanh toán.
class PendingCheckoutStore {
  PendingCheckoutStore._();

  /// Thao tác ghi/xoá đang chạy hoặc đang chờ (null khi rảnh) — mọi thao tác
  /// chạy tuần tự.
  ///
  /// Rảnh thì về null thay vì giữ một future đã xong: `.then` trên future đã
  /// xong chạy callback trong zone tạo ra nó. Giữ lại future cũ (vd của widget
  /// test trước, zone fake async đã chết) thì thao tác sau không bao giờ chạy.
  static Future<void>? _pending;

  static Future<void> _serialize(Future<void> Function() action) {
    final previous = _pending;
    late final Future<void> next;
    next = (previous == null ? action() : previous.then((_) => action()))
        .catchError((Object _) {})
        .whenComplete(() {
      if (identical(_pending, next)) _pending = null;
    });
    _pending = next;
    return next;
  }

  static const _key = 'pending_checkout_v1';

  /// Quá hạn local + khoảng này thì coi như đơn đã chết, không khôi phục.
  static const staleGrace = Duration(minutes: 2);

  static Future<void> save(CheckoutSession session, {
    String? accountId,
    bool Function()? isCurrentSession,
  }) => _serialize(() async {
      final prefs = await SharedPreferences.getInstance();
      if (isCurrentSession != null && !isCurrentSession()) return;
      await prefs.setString(_key, jsonEncode({
        ...session.toJson(),
        if (accountId != null) 'accountId': accountId,
      }));
  });

  static Future<void> clear([String? id]) => _serialize(() async {
      final prefs = await SharedPreferences.getInstance();
      if (id != null) {
        final cur = _read(prefs);
        if (cur != null && cur.id != id) return;
      }
      await prefs.remove(_key);
  });

  /// Trả về đơn còn có thể còn sống, hoặc null (không có / hỏng / quá cũ).
  static Future<CheckoutSession?> load({String? accountId}) async {
    try {
      final pending = _pending;
      if (pending != null) await pending;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final owner = (jsonDecode(raw) as Map<String, dynamic>)['accountId'];
      if (accountId != null && owner != null && owner != accountId) return null;
      final s = _read(prefs);
      if (s == null) return null;
      if (DateTime.now().isAfter(s.localDeadline.add(staleGrace))) {
        await clear(s.id);
        return null;
      }
      return s;
    } catch (_) {
      return null;
    }
  }

  static CheckoutSession? _read(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return CheckoutSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
