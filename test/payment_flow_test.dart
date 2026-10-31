import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/data/pending_checkout_store.dart';
import 'package:snaf/data/repositories/subscription_repository.dart';
import 'package:snaf/providers/subscription_provider.dart';
import 'package:snaf/screens/pro/payment_screen.dart';

class _FakeRepo implements SubscriptionRepository {
  CheckoutStatus status = CheckoutStatus.pending;
  int polls = 0;

  @override
  Future<PlanPricing> getPlans() async => PlanPricing.fallback;

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) async {
    polls++;
    return status;
  }

  @override
  Future<CheckoutStatus> cancelCheckout(String id) async => CheckoutStatus.canceled;

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      throw UnimplementedError();

  @override
  Future<Entitlements> getEntitlements() => throw UnimplementedError();
}

CheckoutSession _session({
  required DateTime expiresAt,
  int? expiresInSeconds,
  DateTime? serverTime,
  DateTime? receivedAt,
}) =>
    CheckoutSession(
      id: 'co_1',
      cycle: BillingCycle.monthly,
      method: PaymentMethod.bankQr,
      amount: 49000,
      expiresAt: expiresAt,
      expiresInSeconds: expiresInSeconds,
      serverTime: serverTime,
      receivedAt: receivedAt,
      qrPayload: 'QR',
    );

/// Access token giả, payload {"sub":"acc_1"}.
const _jwt = 'h.eyJzdWIiOiJhY2NfMSJ9.s';

/// DateTime.now() không bị fake trong widget test → đồng hồ giả, tiến cùng pump.
var _clock = DateTime(2026, 1, 1, 10);

Future<void> _advance(WidgetTester tester, Duration d) async {
  // Đi từng giây để timer 1s/3s thấy đồng hồ giả tiến đúng.
  for (var i = 0; i < d.inSeconds; i++) {
    _clock = _clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
}

Widget _screen(_FakeRepo repo, CheckoutSession s) => ProviderScope(
      overrides: [subscriptionRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(home: PaymentScreen(session: s, now: () => _clock)),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // PaymentScreen đọc accountId từ access token để lưu đơn đang chờ.
    FlutterSecureStorage.setMockInitialValues({'snaf_access_token': _jwt});
    _clock = DateTime(2026, 1, 1, 10);
  });

  group('CheckoutSession.localDeadline', () {
    final received = DateTime(2026, 1, 1, 10);

    test('uu tien expiresInSeconds, bo qua dong ho may lech', () {
      final s = _session(
        expiresAt: DateTime(2020), // máy lệch: expiresAt "đã qua"
        expiresInSeconds: 600,
        receivedAt: received,
      );
      expect(s.localDeadline, received.add(const Duration(minutes: 10)));
    });

    test('fallback expiresAt - serverTime', () {
      final server = DateTime.utc(2030, 5, 5, 8);
      final s = _session(
        expiresAt: server.add(const Duration(minutes: 15)),
        serverTime: server,
        receivedAt: received,
      );
      expect(s.localDeadline, received.add(const Duration(minutes: 15)));
    });

    test('fallback cuoi: expiresAt', () {
      final at = DateTime(2026, 1, 1, 11);
      expect(_session(expiresAt: at, receivedAt: received).localDeadline, at);
    });

    test('fromJson doc expiresInSeconds/serverTime tuy chon va toJson khu hoi', () {
      final s = CheckoutSession.fromJson({
        'id': 'a',
        'cycle': 'YEARLY',
        'method': 'BANK_QR',
        'amount': 399000,
        'expiresAt': '2026-01-01T10:15:00Z',
        'expiresInSeconds': 900,
        'serverTime': '2026-01-01T10:00:00Z',
      });
      expect(s.expiresInSeconds, 900);
      expect(s.serverTime, DateTime.utc(2026, 1, 1, 10));
      final back = CheckoutSession.fromJson(s.toJson());
      expect(back.localDeadline, s.localDeadline);
      expect(back.id, 'a');

      final legacy = CheckoutSession.fromJson({
        'id': 'b',
        'cycle': 'MONTHLY',
        'method': 'BANK_QR',
        'amount': 1,
        'expiresAt': '2026-01-01T10:15:00Z',
      });
      expect(legacy.expiresInSeconds, isNull);
      expect(legacy.serverTime, isNull);
    });
  });

  group('PendingCheckoutStore', () {
    test('luu, doc lai va xoa', () async {
      final s = _session(
          expiresAt: DateTime.now().add(const Duration(minutes: 5)), expiresInSeconds: 300);
      await PendingCheckoutStore.save(s);
      expect((await PendingCheckoutStore.load())?.id, 'co_1');
      await PendingCheckoutStore.clear('khac');
      expect(await PendingCheckoutStore.load(), isNotNull);
      await PendingCheckoutStore.clear('co_1');
      expect(await PendingCheckoutStore.load(), isNull);
    });

    test('don qua cu khong duoc khoi phuc', () async {
      final old = DateTime.now().subtract(const Duration(hours: 1));
      await PendingCheckoutStore.save(_session(
          expiresAt: old.add(const Duration(minutes: 15)),
          expiresInSeconds: 900,
          receivedAt: old));
      expect(await PendingCheckoutStore.load(), isNull);
    });
  });

  group('PaymentScreen', () {
    testWidgets('may lech gio: expiresAt da qua nhung expiresInSeconds con -> van cho va poll',
        (tester) async {
      final repo = _FakeRepo();
      final s = _session(expiresAt: DateTime(2020), expiresInSeconds: 600, receivedAt: _clock);
      await tester.pumpWidget(_screen(repo, s));
      await tester.pump();
      expect(find.textContaining('Đang chờ thanh toán'), findsOneWidget);
      expect(find.text('Mã thanh toán đã hết hạn'), findsNothing);
      final before = repo.polls;
      await tester.pump(const Duration(seconds: 7));
      expect(repo.polls, greaterThan(before));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('dem nguoc ve 0: hien dang kiem tra, van poll, server expired moi ket thuc',
        (tester) async {
      final repo = _FakeRepo();
      final s = _session(
          expiresAt: _clock, expiresInSeconds: 2, receivedAt: _clock);
      await tester.pumpWidget(_screen(repo, s));
      await _advance(tester, const Duration(seconds: 5));
      expect(find.text('Đang kiểm tra...'), findsOneWidget);
      expect(find.text('Mã thanh toán đã hết hạn'), findsNothing);

      final before = repo.polls;
      await _advance(tester, const Duration(seconds: 6));
      expect(repo.polls, greaterThan(before));

      repo.status = CheckoutStatus.expired;
      await _advance(tester, const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('Mã thanh toán đã hết hạn'), findsOneWidget);
      expect(await PendingCheckoutStore.load(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('qua grace ma server van im lang -> tu coi la het han', (tester) async {
      final repo = _FakeRepo();
      final s = _session(
          expiresAt: _clock, expiresInSeconds: 1, receivedAt: _clock);
      await tester.pumpWidget(_screen(repo, s));
      await _advance(tester, const Duration(minutes: 2, seconds: 5));
      expect(find.text('Mã thanh toán đã hết hạn'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('resumed -> poll ngay 1 lan', (tester) async {
      final repo = _FakeRepo();
      final s = _session(
          expiresAt: _clock, expiresInSeconds: 300, receivedAt: _clock);
      await tester.pumpWidget(_screen(repo, s));
      await tester.pump();
      final before = repo.polls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.polls, before + 1);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
