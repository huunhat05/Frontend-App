import 'dart:convert';
import 'dart:math';

/// Một ý định của user giữ nguyên key (idempotency key) khi response bị mất.
/// Đổi input thì bắt đầu ý định mới; ý định đã hoàn tất không thể bị gửi hai lần.
class MealSaveOperation {
  String? _payload;
  String? _key;
  bool _inFlight = false;
  bool _saved = false;
  bool get saved => _saved;

  Future<void> save({
    required Object payload,
    required Future<void> Function(String key) write,
    Future<void> Function()? refresh,
  }) async {
    if (_inFlight) throw StateError('A meal save is already in progress');
    if (saved) return;
    final encoded = jsonEncode(payload);
    if (_payload != encoded) {
      _payload = encoded;
      final random = Random.secure();
      _key = List.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    }
    _inFlight = true;
    try {
      await write(_key!);
      _saved = true;
      // Lỗi đọc lại không được biến một lần ghi đã commit thành lưu thất bại.
      try {
        await refresh?.call();
      } catch (_) {
        // Caller invalidate cache trước khi refresh nên có thể retry sau.
      }
    } finally {
      _inFlight = false;
    }
  }
}
