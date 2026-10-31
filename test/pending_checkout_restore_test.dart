import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/data/models/api_response.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/data/pending_checkout_store.dart';
import 'package:snaf/data/repositories/subscription_repository.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/pending_checkout_restore_provider.dart';
import 'package:snaf/providers/subscription_provider.dart';

class _FakeRepo implements SubscriptionRepository {
  CheckoutStatus status = CheckoutStatus.pending;
  Object? error;
  Completer<void>? gate;
  int polls = 0;

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) async {
    polls++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return status;
  }

  @override
  Future<PlanPricing> getPlans() async => PlanPricing.fallback;

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      throw UnimplementedError();

  @override
  Future<CheckoutStatus> cancelCheckout(String id) => throw UnimplementedError();

  @override
  Future<Entitlements> getEntitlements() => throw UnimplementedError();
}

const _jwt = 'h.eyJzdWIiOiJhY2NfMSJ9.s'; // sub = acc_1

CheckoutSession _session({int expiresIn = 600, DateTime? receivedAt}) => CheckoutSession(
      id: 'co_1',
      cycle: BillingCycle.yearly,
      method: PaymentMethod.bankQr,
      amount: 49000,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      expiresInSeconds: expiresIn,
      receivedAt: receivedAt,
      qrPayload: 'QR',
    );

void main() {
  late _FakeRepo repo;
  late ProviderContainer container;
  late List<PaymentRestoreState> events;
  late ProviderSubscription<PaymentRestoreState> sub;
  CheckoutSession? extra;

  void start() {
    events = [];
    container = ProviderContainer(overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    sub = container.listen(pendingCheckoutRestoreProvider(extra), (prev, next) {
      if (next.event != null && next.eventSeq != prev?.eventSeq) events.add(next);
    });
  }

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'snaf_access_token': _jwt});
    repo = _FakeRepo();
    extra = null;
  });

  test('extra con cho: xac thuc voi server roi hien man thanh toan va luu lai', () async {
    extra = _session();
    start();
    await settle();
    expect(sub.read().session?.id, 'co_1');
    expect(events, isEmpty);
    expect(repo.polls, 1);
    expect((await PendingCheckoutStore.load(accountId: 'acc_1'))?.id, 'co_1');
  });

  test('khong co extra, store co don cho: khoi phuc tu store', () async {
    await PendingCheckoutStore.save(_session(), accountId: 'acc_1');
    start();
    await settle();
    expect(sub.read().session?.id, 'co_1');
  });

  test('khong co extra, store rong: ve chon goi', () async {
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
    expect(repo.polls, 0);
    expect(sub.read().session, isNull);
  });

  test('khong co account (chua dang nhap): ve chon goi, khong goi server', () async {
    FlutterSecureStorage.setMockInitialValues({});
    extra = _session();
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
    expect(repo.polls, 0);
  });

  test('don trong store cua tai khoan khac: ve chon goi', () async {
    await PendingCheckoutStore.save(_session(), accountId: 'acc_other');
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
    expect(repo.polls, 0);
  });

  test('don trong store qua han: ve chon goi, xoa khoi store', () async {
    await PendingCheckoutStore.save(
        _session(expiresIn: 60, receivedAt: DateTime.now().subtract(const Duration(minutes: 10))),
        accountId: 'acc_1');
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
    expect(repo.polls, 0);
    expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
  });

  test('server noi da thanh toan: xoa don, goSuccess voi chu ky cua don', () async {
    extra = _session();
    await PendingCheckoutStore.save(extra!, accountId: 'acc_1');
    repo.status = CheckoutStatus.paid;
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goSuccess]);
    expect(events.single.paidCycle, BillingCycle.yearly);
    expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
  });

  for (final st in [CheckoutStatus.expired, CheckoutStatus.canceled]) {
    test('server noi ${st.name}: xoa don, ve chon goi', () async {
      extra = _session();
      await PendingCheckoutStore.save(extra!, accountId: 'acc_1');
      repo.status = st;
      start();
      await settle();
      expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
      expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
    });
  }

  test('checkout_not_found: ve chon goi (khong xoa store - giu nguyen hanh vi cu)', () async {
    await PendingCheckoutStore.save(_session(), accountId: 'acc_1');
    repo.error = const ApiException(code: 'checkout_not_found', message: 'x');
    start();
    await settle();
    expect(events.map((e) => e.event), [PaymentRestoreEvent.goPro]);
    expect((await PendingCheckoutStore.load(accountId: 'acc_1'))?.id, 'co_1');
  });

  test('loi API khac: failed; thu lai thanh cong thi hien don', () async {
    extra = _session();
    repo.error = const ApiException(code: 'network_error', message: 'x');
    start();
    await settle();
    expect(sub.read().failed, isTrue);
    expect(events, isEmpty);
    repo.error = null;
    container.read(pendingCheckoutRestoreProvider(extra).notifier).restore();
    await settle();
    expect(sub.read().failed, isFalse);
    expect(sub.read().session?.id, 'co_1');
  });

  test('loi bat ky: failed', () async {
    extra = _session();
    repo.error = StateError('boom');
    start();
    await settle();
    expect(sub.read().failed, isTrue);
  });

  test('phien cu trong luc cho server: bo qua het', () async {
    extra = _session();
    final gate = Completer<void>();
    repo.gate = gate;
    start();
    await settle();
    container.read(tokenStorageProvider).beginSession();
    gate.complete();
    await settle();
    expect(sub.read().session, isNull);
    expect(sub.read().failed, isFalse);
    expect(events, isEmpty);
    expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
  });

  test('phien cu + loi API: khong hien nut thu lai', () async {
    extra = _session();
    final gate = Completer<void>();
    repo.gate = gate;
    repo.error = StateError('boom');
    start();
    await settle();
    container.read(tokenStorageProvider).beginSession();
    gate.complete();
    await settle();
    expect(sub.read().failed, isFalse);
  });

  test('dispose giua chung: ket qua tre khong gay loi', () async {
    extra = _session();
    final gate = Completer<void>();
    repo.gate = gate;
    start();
    await settle();
    sub.close();
    container.dispose();
    gate.complete();
    await settle();
    expect(events, isEmpty);
    expect(await PendingCheckoutStore.load(accountId: 'acc_1'), isNull);
  });
}
