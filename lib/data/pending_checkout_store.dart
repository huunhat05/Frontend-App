import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/billing.dart';

/// Lưu đơn thanh toán đang chờ để khôi phục khi reload trang web / app bị
/// kill giữa chừng (GoRouter `extra` mất khi reload). Mọi lỗi storage đều
/// bị nuốt — đây chỉ là tiện ích, không được làm hỏng luồng thanh toán.
class PendingCheckoutStore {
  PendingCheckoutStore._();

  static const _key = 'pending_checkout_v1';

  /// Quá hạn local + khoảng này thì coi như đơn đã chết, không khôi phục.
  static const staleGrace = Duration(minutes: 2);

  static Future<void> save(CheckoutSession session) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(session.toJson()));
    } catch (_) {}
  }

  static Future<void> clear([String? id]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (id != null) {
        final cur = _read(prefs);
        if (cur != null && cur.id != id) return;
      }
      await prefs.remove(_key);
    } catch (_) {}
  }

  /// Trả về đơn còn có thể còn sống, hoặc null (không có / hỏng / quá cũ).
  static Future<CheckoutSession?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = _read(prefs);
      if (s == null) return null;
      if (DateTime.now().isAfter(s.localDeadline.add(staleGrace))) {
        await prefs.remove(_key);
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
