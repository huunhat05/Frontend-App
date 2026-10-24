import 'dart:math';

/// Chu kỳ kiểm tra lại trạng thái bảo trì: 30 s ± 5 s ngẫu nhiên (jitter) để
/// nhiều máy không dồn request vào server cùng lúc khi bảo trì kết thúc.
const Duration kMaintenanceRecheckBase = Duration(seconds: 30);
const Duration kMaintenanceRecheckJitter = Duration(seconds: 5);

/// Độ trễ cho lần kiểm tra kế tiếp, trong [base - jitter, base + jitter].
Duration maintenanceRecheckDelay(
  Random random, {
  Duration base = kMaintenanceRecheckBase,
  Duration jitter = kMaintenanceRecheckJitter,
}) {
  final spanMs = jitter.inMilliseconds * 2;
  final offsetMs = spanMs <= 0 ? 0 : random.nextInt(spanMs + 1) - jitter.inMilliseconds;
  return Duration(milliseconds: base.inMilliseconds + offsetMs);
}

/// Throttle theo thời gian: [tryAcquire] chỉ trả true nhiều nhất một lần mỗi
/// [interval]. [now] có thể inject để test.
class EventThrottle {
  EventThrottle(this.interval, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final Duration interval;
  final DateTime Function() _now;
  DateTime? _last;

  bool tryAcquire() {
    final t = _now();
    final last = _last;
    if (last != null && t.difference(last) < interval) return false;
    _last = t;
    return true;
  }
}
