import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_messages.dart';
import '../data/models/api_response.dart';
import '../data/models/billing.dart';
import '../data/pending_checkout_store.dart';
import 'auth_provider.dart';
import 'subscription_provider.dart';

/// Việc một lần mà màn checkout cần làm (toast / điều hướng).
enum CheckoutEvent {
  /// Tạo đơn xong → (toast đổi giá nếu [CheckoutState.message] != null) rồi
  /// sang màn thanh toán với [CheckoutState.session].
  created,

  /// Billing chưa mở → toast info (kèm icon đồng hồ) với [CheckoutState.message].
  billingUnavailable,

  /// Lỗi → toast lỗi với [CheckoutState.message].
  failed,
}

@immutable
class CheckoutState {
  final bool submitting;
  final CheckoutEvent? event;
  final int eventSeq;
  final CheckoutSession? session;
  final String? message;

  const CheckoutState({
    this.submitting = false,
    this.event,
    this.eventSeq = 0,
    this.session,
    this.message,
  });
}

final checkoutProvider =
    NotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>(CheckoutNotifier.new);

/// Tạo đơn thanh toán: lưu đơn chờ để khôi phục, phát hiện giá chốt khác giá
/// đang hiện, chặn kết quả của phiên đăng nhập cũ. Toast/điều hướng do màn hình
/// làm theo [CheckoutState.event].
class CheckoutNotifier extends AutoDisposeNotifier<CheckoutState> {
  bool _alive = true;
  int _seq = 0;

  @override
  CheckoutState build() {
    _alive = true;
    ref.onDispose(() => _alive = false);
    return const CheckoutState();
  }

  void _emit(CheckoutEvent event, {CheckoutSession? session, String? message}) {
    if (!_alive) return;
    state = CheckoutState(
      submitting: state.submitting,
      event: event,
      eventSeq: ++_seq,
      session: session,
      message: message,
    );
  }

  /// [shownAmount]: giá đang hiện trên màn lúc bấm "Thanh toán".
  Future<void> pay(BillingCycle cycle, PaymentMethod method, {required int shownAmount}) async {
    if (state.submitting) return;
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    bool current() => _alive && storage.isCurrentSession(generation);
    state = CheckoutState(submitting: true, eventSeq: state.eventSeq);
    try {
      final repo = ref.read(subscriptionRepositoryProvider);
      final session = await repo.createCheckout(cycle, method);
      if (!current()) return;
      final account = await storage.readAccountId();
      if (!current()) return;
      if (account != null) {
        await PendingCheckoutStore.save(session,
            accountId: account, isCurrentSession: current);
      }
      if (!current()) return;
      // Giá chốt ở server lúc tạo đơn — admin vừa bật/tắt ưu đãi thì báo cho user.
      String? notice;
      if (session.amount != shownAmount) {
        notice = session.amount > shownAmount
            ? AppMessages.promoEnded(formatVnd(session.amount))
            : AppMessages.priceUpdated(formatVnd(session.amount));
      }
      ref.invalidate(planPricingProvider);
      _emit(CheckoutEvent.created, session: session, message: notice);
    } on ApiException catch (e) {
      if (!_alive) return;
      if (e.code == 'billing_unavailable') {
        _emit(CheckoutEvent.billingUnavailable, message: e.message);
      } else {
        _emit(CheckoutEvent.failed, message: e.friendlyMessage);
      }
    } catch (_) {
      _emit(CheckoutEvent.failed, message: AppMessages.createTransactionFailed);
    } finally {
      if (_alive) {
        state = CheckoutState(
          submitting: false,
          event: state.event,
          eventSeq: state.eventSeq,
          session: state.session,
          message: state.message,
        );
      }
    }
  }
}
