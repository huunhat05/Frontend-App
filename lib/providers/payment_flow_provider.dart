import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/billing.dart';
import '../data/pending_checkout_store.dart';
import 'auth_provider.dart';
import 'subscription_provider.dart';

/// Khoá của [paymentFlowProvider]: đơn đang chờ + đồng hồ máy (chỉ để test).
@immutable
class PaymentFlowArgs {
  final CheckoutSession session;
  final DateTime Function()? now;

  const PaymentFlowArgs(this.session, {this.now});

  @override
  bool operator ==(Object other) =>
      other is PaymentFlowArgs && identical(other.session, session) && other.now == now;

  @override
  int get hashCode => Object.hash(identityHashCode(session), now);
}

/// Việc một lần mà UI cần làm (toast / điều hướng) sau khi notifier xử lý xong.
enum PaymentFlowEvent {
  /// Đã thanh toán → sang màn thành công.
  paid,

  /// Huỷ xong (đơn không còn chờ) → rời màn.
  leave,

  /// Kiểm tra tay: server nói vẫn đang chờ.
  stillPending,

  /// Kiểm tra tay bị lỗi.
  checkFailed,

  /// Huỷ đơn bị lỗi.
  cancelFailed,
}

@immutable
class PaymentFlowState {
  final CheckoutStatus status;
  final Duration left;

  /// Đồng hồ máy đã về 0 nhưng vẫn chờ server (xem grace).
  final bool overdue;

  /// Đang kiểm tra tay ("Tôi đã thanh toán").
  final bool checking;
  final bool cancelling;
  final bool paid;

  /// Sự kiện của lần phát này (null nếu không có); [eventSeq] tăng mỗi lần có sự kiện.
  final PaymentFlowEvent? event;
  final int eventSeq;

  const PaymentFlowState({
    this.status = CheckoutStatus.pending,
    this.left = Duration.zero,
    this.overdue = false,
    this.checking = false,
    this.cancelling = false,
    this.paid = false,
    this.event,
    this.eventSeq = 0,
  });

  /// Đơn đã kết thúc (hết hạn / huỷ) — không còn chờ.
  bool get ended => status != CheckoutStatus.pending;
}

final paymentFlowProvider = NotifierProvider.autoDispose
    .family<PaymentFlowNotifier, PaymentFlowState, PaymentFlowArgs>(PaymentFlowNotifier.new);

/// Logic chờ thanh toán: đếm ngược, poll trạng thái, huỷ đơn, hết hạn và chặn
/// kết quả của phiên đăng nhập cũ. Toast/điều hướng do màn hình làm theo
/// [PaymentFlowState.event].
class PaymentFlowNotifier extends AutoDisposeFamilyNotifier<PaymentFlowState, PaymentFlowArgs> {
  /// Quá hạn theo đồng hồ máy vẫn tiếp tục hỏi server (nguồn sự thật) trong
  /// khoảng này; hết khoảng mà server vẫn chưa nói gì mới tự coi là hết hạn.
  static const _overdueGrace = Duration(minutes: 2);

  Timer? _poll;
  Timer? _tick;
  bool _alive = true;
  late final int _sessionGeneration;

  CheckoutStatus _status = CheckoutStatus.pending;
  Duration _left = Duration.zero;
  bool _overdue = false;
  bool _checking = false;
  bool _cancelling = false;
  bool _paid = false;
  int _seq = 0;

  CheckoutSession get _s => arg.session;

  bool get _currentSession => _alive && ref.read(tokenStorageProvider)
      .isCurrentSession(_sessionGeneration);

  /// Có thể mở hộp thoại huỷ không (màn hình tự thêm điều kiện dialog đang mở).
  bool get canCancel => _currentSession && !_cancelling && !_paid;

  @override
  PaymentFlowState build(PaymentFlowArgs arg) {
    _sessionGeneration = ref.read(tokenStorageProvider).sessionGeneration;
    ref.onDispose(() {
      _alive = false;
      _stopTimers();
    });
    _persist();
    _updateLeft(publish: false);
    _startTimers();
    // Vừa khôi phục: biết ngay đơn còn sống hay đã xong.
    checkStatus();
    return _snapshot();
  }

  PaymentFlowState _snapshot([PaymentFlowEvent? event]) => PaymentFlowState(
        status: _status,
        left: _left,
        overdue: _overdue,
        checking: _checking,
        cancelling: _cancelling,
        paid: _paid,
        event: event,
        eventSeq: event == null ? _seq : ++_seq,
      );

  void _publish([PaymentFlowEvent? event]) {
    if (_alive) state = _snapshot(event);
  }

  Future<void> _persist() async {
    final storage = ref.read(tokenStorageProvider);
    final account = await storage.readAccountId();
    if (!_currentSession || account == null) return;
    await PendingCheckoutStore.save(_s, accountId: account,
        isCurrentSession: () => _currentSession);
  }

  void _startTimers() {
    _stopTimers();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateLeft());
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => checkStatus());
  }

  void _stopTimers() {
    _poll?.cancel();
    _tick?.cancel();
  }

  /// Quay lại từ app ngân hàng → cập nhật đếm ngược và hỏi ngay.
  void onResume() {
    if (!_alive) return;
    _updateLeft();
    checkStatus();
  }

  void _updateLeft({bool publish = true}) {
    if (_paid || _status != CheckoutStatus.pending) return;
    final left = _s.localDeadline.difference(arg.now?.call() ?? DateTime.now());
    final overdue = left <= Duration.zero;
    _left = overdue ? Duration.zero : left;
    _overdue = overdue;
    if (publish) _publish();
    // Không dừng poll chỉ vì đếm ngược về 0 (đồng hồ máy có thể lệch): chờ
    // server báo expired, quá grace mà vẫn im lặng mới tự coi là hết hạn.
    if (overdue && left.abs() > _overdueGrace) {
      _stopTimers();
      PendingCheckoutStore.clear(_s.id);
      _status = CheckoutStatus.expired;
      if (publish) _publish();
    }
  }

  Future<void> checkStatus({bool manual = false}) async {
    if (!_currentSession || _checking || _cancelling || _paid || _status != CheckoutStatus.pending) return;
    _checking = true;
    if (manual) _publish();
    PaymentFlowEvent? event;
    try {
      final status = await ref.read(subscriptionRepositoryProvider).getCheckoutStatus(_s.id);
      if (!_currentSession) return;
      if (status == CheckoutStatus.paid) {
        _paid = true;
        _stopTimers();
        PendingCheckoutStore.clear(_s.id);
        ref.invalidate(entitlementsProvider);
        event = PaymentFlowEvent.paid;
        return;
      }
      if (status != CheckoutStatus.pending) {
        _stopTimers();
        PendingCheckoutStore.clear(_s.id);
        _status = status;
        _publish();
      } else if (manual) {
        event = PaymentFlowEvent.stillPending;
      }
    } catch (_) {
      if (manual && _alive) event = PaymentFlowEvent.checkFailed;
    } finally {
      _checking = false;
      if (manual || event == PaymentFlowEvent.paid) _publish(event);
    }
  }

  /// Gọi sau khi người dùng xác nhận hộp thoại huỷ.
  Future<void> cancel() async {
    // Đã thanh toán (hoặc đang chuyển sang màn thành công) trong lúc mở dialog -> không huỷ.
    if (!_currentSession || _paid) return;
    _cancelling = true;
    _stopTimers();
    PaymentFlowEvent? event;
    try {
      final status = await ref.read(subscriptionRepositoryProvider).cancelCheckout(_s.id);
      if (!_currentSession) return;
      if (status == CheckoutStatus.pending) {
        throw StateError('Checkout is still pending');
      }
      await PendingCheckoutStore.clear(_s.id);
      if (!_currentSession) return;
      if (status == CheckoutStatus.paid) {
        _paid = true;
        ref.invalidate(entitlementsProvider);
        event = PaymentFlowEvent.paid;
      } else if (!_paid) {
        event = PaymentFlowEvent.leave;
      }
    } catch (_) {
      if (!_alive) return;
      event = PaymentFlowEvent.cancelFailed;
      // Giữ người dùng ở lại màn hình: bật lại đếm ngược + kiểm tra trạng thái.
      if (_status == CheckoutStatus.pending && !_paid) _startTimers();
    } finally {
      _cancelling = false;
      _publish(event);
    }
  }
}
