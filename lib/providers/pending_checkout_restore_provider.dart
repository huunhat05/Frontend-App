import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/api_response.dart';
import '../data/models/billing.dart';
import '../data/pending_checkout_store.dart';
import 'auth_provider.dart';
import 'subscription_provider.dart';

/// Việc một lần mà route thanh toán cần làm (điều hướng).
enum PaymentRestoreEvent {
  /// Không có gì để khôi phục / đơn đã chết → về chọn gói.
  goPro,

  /// Đơn đã thanh toán → màn thành công với chu kỳ [PaymentRestoreState.paidCycle].
  goSuccess,
}

@immutable
class PaymentRestoreState {
  /// Đơn còn chờ đã xác thực với server → hiện màn thanh toán.
  final CheckoutSession? session;

  /// Không kiểm tra được với server (lỗi mạng...) → hiện nút "Thử lại".
  final bool failed;
  final PaymentRestoreEvent? event;
  final int eventSeq;
  final BillingCycle? paidCycle;

  const PaymentRestoreState({
    this.session,
    this.failed = false,
    this.event,
    this.eventSeq = 0,
    this.paidCycle,
  });
}

/// Khoá: session lấy từ `extra` của route (null nếu mất / không đúng kiểu →
/// khôi phục từ storage). Giữ nguyên identity của session.
final pendingCheckoutRestoreProvider = NotifierProvider.autoDispose
    .family<PendingCheckoutRestoreNotifier, PaymentRestoreState, CheckoutSession?>(
        PendingCheckoutRestoreNotifier.new);

/// Khôi phục + xác thực đơn đang chờ khi vào màn thanh toán (kể cả sau khi app
/// bị kill). Không bao giờ hiện hướng dẫn chuyển khoản trước khi server xác nhận
/// đơn còn chờ và thuộc tài khoản hiện tại.
class PendingCheckoutRestoreNotifier
    extends AutoDisposeFamilyNotifier<PaymentRestoreState, CheckoutSession?> {
  bool _alive = true;
  bool _redirected = false;
  int _seq = 0;

  @override
  PaymentRestoreState build(CheckoutSession? arg) {
    _alive = true;
    ref.onDispose(() => _alive = false);
    // Chạy sau khi build xong để restore() đọc/ghi được state.
    Future.microtask(() {
      if (_alive) restore();
    });
    return const PaymentRestoreState();
  }

  void _emit(PaymentRestoreEvent event, {BillingCycle? paidCycle}) {
    if (!_alive) return;
    state = PaymentRestoreState(
        event: event, eventSeq: ++_seq, paidCycle: paidCycle);
  }

  /// Chạy lúc dựng và khi bấm "Thử lại".
  Future<void> restore() async {
    final storage = ref.read(tokenStorageProvider);
    final repo = ref.read(subscriptionRepositoryProvider);
    final generation = storage.sessionGeneration;
    bool current() => _alive && storage.isCurrentSession(generation);
    if (state.failed) {
      state = PaymentRestoreState(eventSeq: state.eventSeq);
    }
    try {
      final owner = await storage.readAccountId();
      if (!current()) return;
      final extra = arg;
      final stored = owner == null
          ? null
          : extra ?? await PendingCheckoutStore.load(accountId: owner);
      if (!current()) return;
      if (stored != null) {
        // Cũng xác thực các bản ghi cũ không có định danh tài khoản. Không bao giờ
        // hiện hướng dẫn chuyển khoản đã lưu trước khi xác nhận đúng chủ đơn.
        final status = await repo.getCheckoutStatus(stored.id);
        if (!current()) return;
        if (status == CheckoutStatus.pending) {
          await PendingCheckoutStore.save(stored,
              accountId: owner, isCurrentSession: current);
          if (current()) {
            state = PaymentRestoreState(session: stored, eventSeq: state.eventSeq);
          }
          return;
        }
        await PendingCheckoutStore.clear(stored.id);
        if (!current()) return;
        if (status == CheckoutStatus.paid) {
          ref.invalidate(entitlementsProvider);
          _emit(PaymentRestoreEvent.goSuccess, paidCycle: stored.cycle);
          return;
        }
      }
      if (_redirected || !_alive) return;
      _redirected = true;
      _emit(PaymentRestoreEvent.goPro);
    } on ApiException catch (e) {
      if (!current()) return;
      if (e.code == 'checkout_not_found') {
        _emit(PaymentRestoreEvent.goPro);
      } else {
        state = PaymentRestoreState(failed: true, eventSeq: state.eventSeq);
      }
    } catch (_) {
      if (current()) {
        state = PaymentRestoreState(failed: true, eventSeq: state.eventSeq);
      }
    }
  }

}
