import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/constants/app_messages.dart';
import 'package:snaf/data/models/api_response.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/data/pending_checkout_store.dart';
import 'package:snaf/data/repositories/subscription_repository.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/checkout_provider.dart';
import 'package:snaf/providers/subscription_provider.dart';

class _FakeRepo implements SubscriptionRepository {
  int amount = 49000;
  Object? error;
  Completer<void>? gate;
  int creates = 0;

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) async {
    creates++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return CheckoutSession(
      id: 'co_1',
      cycle: cycle,
      method: method,
      amount: amount,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      expiresInSeconds: 600,
      qrPayload: 'QR',
    );
  }

  @override
  Future<PlanPricing> getPlans() async => PlanPricing.fallback;

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) => throw UnimplementedError();

  @override
  Future<CheckoutStatus> cancelCheckout(String id) => throw UnimplementedError();

  @override
  Future<Entitlements> getEntitlements() => throw UnimplementedError();
}

/// Access token giả, payload {"sub":"acc_1"}.
const _jwt = 'h.eyJzdWIiOiJhY2NfMSJ9.s';

void main() {
  late _FakeRepo repo;
  late ProviderContainer container;
  late List<CheckoutState> events;
  late ProviderSubscription<CheckoutState> sub;

  void start() {
    events = [];
    container = ProviderContainer(overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    sub = container.listen(checkoutProvider, (prev, next) {
      if (next.event != null && next.eventSeq != prev?.eventSeq) events.add(next);
    });
  }

  Future<void> pay({int shown = 49000}) => container
      .read(checkoutProvider.notifier)
      .pay(BillingCycle.monthly, PaymentMethod.bankQr, shownAmount: shown);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'snaf_access_token': _jwt});
    repo = _FakeRepo();
  });

  test('thanh cong cung gia: created, luu don cho, khong co thong bao gia', () async {
    start();
    await pay();
    expect(events, hasLength(1));
    expect(events.single.event, CheckoutEvent.created);
    expect(events.single.session!.id, 'co_1');
    expect(events.single.message, isNull);
    expect(sub.read().submitting, isFalse);
    final saved = await PendingCheckoutStore.load(accountId: 'acc_1');
    expect(saved?.id, 'co_1');
  });

  test('server chot gia cao hon: thong bao het uu dai', () async {
    repo.amount = 69000;
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.created);
    expect(events.single.message, AppMessages.promoEnded(formatVnd(69000)));
  });

  test('server chot gia thap hon: thong bao gia cap nhat', () async {
    repo.amount = 29000;
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.created);
    expect(events.single.message, AppMessages.priceUpdated(formatVnd(29000)));
  });

  test('khong co account id: van created nhung khong luu don cho', () async {
    FlutterSecureStorage.setMockInitialValues({});
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.created);
    expect(await PendingCheckoutStore.load(), isNull);
  });

  test('ApiException billing_unavailable: billingUnavailable voi message goc', () async {
    repo.error = const ApiException(code: 'billing_unavailable', message: 'Chua mo');
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.billingUnavailable);
    expect(events.single.message, 'Chua mo');
    expect(sub.read().submitting, isFalse);
  });

  test('ApiException khac: failed voi friendlyMessage', () async {
    repo.error = const ApiException(code: 'x', message: 'Loi may chu');
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.failed);
    expect(events.single.message, 'Loi may chu');
  });

  test('loi bat ky: failed voi createTransactionFailed', () async {
    repo.error = StateError('boom');
    start();
    await pay();
    expect(events.single.event, CheckoutEvent.failed);
    expect(events.single.message, AppMessages.createTransactionFailed);
    expect(sub.read().submitting, isFalse);
  });

  test('bam hai lan khi dang gui: chi tao mot don', () async {
    final gate = Completer<void>();
    repo.gate = gate;
    start();
    final first = pay();
    expect(sub.read().submitting, isTrue);
    await pay();
    expect(repo.creates, 1);
    gate.complete();
    await first;
    expect(events, hasLength(1));
  });

  test('phien cu sau khi tao don: bo qua, khong luu, khong su kien, het submitting', () async {
    final gate = Completer<void>();
    repo.gate = gate;
    start();
    final f = pay();
    container.read(tokenStorageProvider).beginSession();
    gate.complete();
    await f;
    expect(events, isEmpty);
    expect(sub.read().submitting, isFalse);
    expect(await PendingCheckoutStore.load(), isNull);
  });

  test('phien cu nhung API loi: van bao loi (giu nguyen hanh vi cu)', () async {
    final gate = Completer<void>();
    repo.gate = gate;
    repo.error = const ApiException(code: 'x', message: 'Loi');
    start();
    final f = pay();
    container.read(tokenStorageProvider).beginSession();
    gate.complete();
    await f;
    expect(events.single.event, CheckoutEvent.failed);
  });

  test('dispose giua chung: ket qua tre khong gay loi, khong luu don', () async {
    final gate = Completer<void>();
    repo.gate = gate;
    start();
    final f = pay();
    sub.close();
    container.dispose();
    gate.complete();
    await f;
    expect(events, isEmpty);
    expect(await PendingCheckoutStore.load(), isNull);
  });
}
