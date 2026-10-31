import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/data/pending_checkout_store.dart';
import 'package:snaf/data/repositories/subscription_repository.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/payment_flow_provider.dart';
import 'package:snaf/providers/subscription_provider.dart';

class _FakeRepo implements SubscriptionRepository {
  CheckoutStatus status = CheckoutStatus.pending;
  Object? pollError;
  Completer<CheckoutStatus>? pollGate;
  CheckoutStatus cancelResult = CheckoutStatus.canceled;
  Object? cancelError;
  int polls = 0;
  int cancels = 0;

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) async {
    polls++;
    final gate = pollGate;
    if (gate != null) return gate.future;
    if (pollError != null) throw pollError!;
    return status;
  }

  @override
  Future<CheckoutStatus> cancelCheckout(String id) async {
    cancels++;
    if (cancelError != null) throw cancelError!;
    return cancelResult;
  }

  @override
  Future<PlanPricing> getPlans() async => PlanPricing.fallback;

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      throw UnimplementedError();

  @override
  Future<Entitlements> getEntitlements() => throw UnimplementedError();
}

/// Access token giả, payload {"sub":"acc_1"}.
const _jwt = 'h.eyJzdWIiOiJhY2NfMSJ9.s';

var _clock = DateTime(2026, 1, 1, 10);

CheckoutSession _session({int expiresIn = 600}) => CheckoutSession(
      id: 'co_1',
      cycle: BillingCycle.monthly,
      method: PaymentMethod.bankQr,
      amount: 49000,
      expiresAt: _clock.add(Duration(seconds: expiresIn)),
      expiresInSeconds: expiresIn,
      receivedAt: _clock,
      qrPayload: 'QR',
    );

/// Timer của testWidgets chạy trên đồng hồ giả: pump từng giây để cả timer lẫn
/// đồng hồ máy giả cùng tiến.
Future<void> _advance(WidgetTester tester, Duration d) async {
  for (var i = 0; i < d.inSeconds; i++) {
    _clock = _clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  late _FakeRepo repo;
  late ProviderContainer container;
  late PaymentFlowArgs args;
  late List<PaymentFlowEvent> events;
  late ProviderSubscription<PaymentFlowState> sub;

  PaymentFlowState current() => sub.read();
  PaymentFlowNotifier notifier() => container.read(paymentFlowProvider(args).notifier);

  void start({int expiresIn = 600}) {
    args = PaymentFlowArgs(_session(expiresIn: expiresIn), now: () => _clock);
    events = [];
    container = ProviderContainer(overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    sub = container.listen(paymentFlowProvider(args), (prev, next) {
      if (next.event != null && next.eventSeq != prev?.eventSeq) events.add(next.event!);
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'snaf_access_token': _jwt});
    _clock = DateTime(2026, 1, 1, 10);
    repo = _FakeRepo();
  });

  testWidgets('khoi tao: hoi server ngay, dem nguoc dung, poll moi 3 giay', (tester) async {
    start();
    await tester.pump();
    expect(repo.polls, 1);
    expect(current().status, CheckoutStatus.pending);
    expect(current().left, const Duration(minutes: 10));
    await _advance(tester, const Duration(seconds: 9));
    expect(repo.polls, 4);
    expect(current().left, const Duration(minutes: 9, seconds: 51));
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('poll toi khi paid -> trang thai paid, phat su kien, dung poll', (tester) async {
    start();
    await _advance(tester, const Duration(seconds: 4));
    repo.status = CheckoutStatus.paid;
    await _advance(tester, const Duration(seconds: 3));
    expect(current().paid, isTrue);
    expect(events, [PaymentFlowEvent.paid]);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 12));
    expect(repo.polls, polls);
    expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('poll toi khi server bao expired -> ended, dung poll', (tester) async {
    start();
    await _advance(tester, const Duration(seconds: 4));
    repo.status = CheckoutStatus.expired;
    await _advance(tester, const Duration(seconds: 3));
    expect(current().status, CheckoutStatus.expired);
    expect(current().ended, isTrue);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 9));
    expect(repo.polls, polls);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('dem nguoc ve 0 van poll; qua grace 2 phut server im lang -> tu het han', (tester) async {
    start(expiresIn: 2);
    await _advance(tester, const Duration(seconds: 5));
    expect(current().overdue, isTrue);
    expect(current().left, Duration.zero);
    expect(current().status, CheckoutStatus.pending);
    final before = repo.polls;
    await _advance(tester, const Duration(minutes: 2));
    expect(repo.polls, greaterThan(before));
    await _advance(tester, const Duration(seconds: 5));
    expect(current().status, CheckoutStatus.expired);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 9));
    expect(repo.polls, polls);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('cancel -> leave, dung poll', (tester) async {
    start();
    await tester.pump();
    await notifier().cancel();
    expect(repo.cancels, 1);
    expect(events, [PaymentFlowEvent.leave]);
    expect(current().cancelling, isFalse);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 9));
    expect(repo.polls, polls);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('cancel tra ve paid -> su kien paid', (tester) async {
    start();
    await tester.pump();
    repo.cancelResult = CheckoutStatus.paid;
    await notifier().cancel();
    expect(current().paid, isTrue);
    expect(events, [PaymentFlowEvent.paid]);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('cancel loi -> cancelFailed va bat lai poll', (tester) async {
    start();
    await tester.pump();
    repo.cancelError = StateError('x');
    await notifier().cancel();
    expect(events, [PaymentFlowEvent.cancelFailed]);
    expect(current().cancelling, isFalse);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 6));
    expect(repo.polls, greaterThan(polls));
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('loi API khi poll tu dong: im lang, van poll tiep', (tester) async {
    repo.pollError = StateError('network');
    start();
    await _advance(tester, const Duration(seconds: 7));
    expect(events, isEmpty);
    expect(current().status, CheckoutStatus.pending);
    expect(repo.polls, greaterThanOrEqualTo(3));
    repo.pollError = null;
    repo.status = CheckoutStatus.paid;
    await _advance(tester, const Duration(seconds: 3));
    expect(current().paid, isTrue);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('kiem tra tay: loi, van cho, checking tro lai false', (tester) async {
    start();
    await tester.pump();
    repo.pollError = StateError('network');
    await notifier().checkStatus(manual: true);
    expect(events, [PaymentFlowEvent.checkFailed]);
    repo.pollError = null;
    await notifier().checkStatus(manual: true);
    expect(events, [PaymentFlowEvent.checkFailed, PaymentFlowEvent.stillPending]);
    expect(current().checking, isFalse);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('ket qua cua phien cu bi bo qua', (tester) async {
    final gate = Completer<CheckoutStatus>();
    repo.pollGate = gate;
    start();
    await tester.pump();
    expect(repo.polls, 1);
    container.read(tokenStorageProvider).beginSession(); // đăng nhập/đăng xuất
    gate.complete(CheckoutStatus.paid);
    await tester.pump();
    expect(current().paid, isFalse);
    expect(current().status, CheckoutStatus.pending);
    expect(events, isEmpty);
    expect(notifier().canCancel, isFalse);
    // Phiên cũ không poll nữa.
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 9));
    expect(repo.polls, polls);
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('dispose huy timer, ket qua tre khong gay loi', (tester) async {
    final gate = Completer<CheckoutStatus>();
    repo.pollGate = gate;
    start();
    await tester.pump();
    sub.close();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(); // autoDispose
    gate.complete(CheckoutStatus.paid);
    final polls = repo.polls;
    await _advance(tester, const Duration(seconds: 12));
    expect(repo.polls, polls);
    expect(tester.takeException(), isNull);
  });
}
