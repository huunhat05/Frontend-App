import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/demo/demo_store.dart';
import 'package:snaf/data/models/api_response.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/data/demo/demo_repositories.dart';
import 'package:snaf/data/repositories/subscription_repository.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/coach_provider.dart';
import 'package:snaf/providers/subscription_provider.dart';
import 'package:snaf/screens/pro/checkout_screen.dart';
import 'package:snaf/screens/pro/pro_screen.dart';

Entitlements _free() => const Entitlements(
      plan: PlanType.free,
      photoAnalysis: Quota(limit: 3, used: 1, remaining: 2),
      suggestion: Quota(limit: 1, used: 0, remaining: 1),
      coach: Quota(limit: 5, used: 5, remaining: 0),
      historyDays: 30,
      coachHistoryDays: 7,
    );

class _FixedEntitlements extends EntitlementsNotifier {
  _FixedEntitlements(this.value);
  final Entitlements value;

  @override
  Future<Entitlements?> build() async => value;
}


Entitlements _pro() => const Entitlements(
      plan: PlanType.pro,
      photoAnalysis: Quota(limit: 30, used: 0, remaining: 30),
      suggestion: Quota(limit: 20, used: 0, remaining: 20),
      coach: Quota(limit: 20, used: 0, remaining: 20),
      historyDays: 0,
      coachHistoryDays: 0,
    );

/// Repo giả: mỗi lần getEntitlements trả 1 Completer để test tự quyết thứ tự về.
class _PendingRepo implements SubscriptionRepository {
  final calls = <Completer<Entitlements>>[];

  @override
  Future<Entitlements> getEntitlements() {
    final c = Completer<Entitlements>();
    calls.add(c);
    return c.future;
  }

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      throw UnimplementedError();
  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) => throw UnimplementedError();
  @override
  Future<void> cancelCheckout(String id) async {}
}

class _FakeAuth extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

final _emailProvider = StateProvider<String?>((_) => 'a@x.com');

Future<void> _pump() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Widget _app(Widget child, Entitlements e) => ProviderScope(
      overrides: [entitlementsProvider.overrideWith(() => _FixedEntitlements(e))],
      child: MaterialApp(home: child),
    );

void main() {
  group('Entitlements', () {
    test('Free xem được 30 ngày gần nhất tính cả hôm nay', () {
      final e = _free();
      final now = DateTime.now();
      expect(e.canViewDate(DateTime(now.year, now.month, now.day - 29)), isTrue);
      expect(e.canViewDate(DateTime(now.year, now.month, now.day - 30)), isFalse);
    });

    test('parse JSON từ /me/entitlements', () {
      final e = Entitlements.fromJson({
        'plan': 'PRO',
        'source': 'PAYMENT',
        'expiresAt': '2026-10-08T10:00:00',
        'photoAnalysis': {'limit': 30, 'used': 4, 'remaining': 26},
        'suggestion': {'limit': 20, 'used': 0, 'remaining': 20},
        'coach': {'limit': 20, 'used': 1, 'remaining': 19},
        'historyDays': 0,
        'coachHistoryDays': 0,
      });
      expect(e.isPro, isTrue);
      expect(e.source, PlanSource.payment);
      expect(e.photoAnalysis.remaining, 26);
      expect(e.canViewDate(DateTime(2020)), isTrue);
    });
  });

  test('formatVnd và giá gói', () {
    expect(formatVnd(399000), '399.000đ');
    expect(formatVnd(49000), '49.000đ');
    expect(formatVnd(500), '500đ');
    expect(BillingCycle.yearly.perMonth, 46583);
    expect(BillingCycle.yearly.savePercent, 32);
  });

  group('DemoStore gói Free/Pro', () {
    test('Free: hết 3 lượt chụp thì báo ai_daily_limit_exceeded', () {
      final store = DemoStore();
      for (var i = 0; i < 3; i++) {
        store.analyzeImage(mealType: MealType.lunch);
      }
      expect(
        () => store.analyzeImage(mealType: MealType.lunch),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ai_daily_limit_exceeded')),
      );
      expect(store.entitlements().photoAnalysis.remaining, 0);
    });

    test('Free: ngày quá 30 ngày → pro_required; lên Pro thì xem được', () {
      final store = DemoStore()..qrConfirmDelay = Duration.zero;
      final old = DateTime.now().subtract(const Duration(days: 45));
      expect(
        () => store.dayData(old),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'pro_required')),
      );
      final s = store.createCheckout(BillingCycle.monthly, PaymentMethod.bankQr);
      expect(store.checkoutStatus(s.id), CheckoutStatus.paid);
      expect(() => store.dayData(old), returnsNormally);
    });

    test('Thanh toán QR xác nhận xong thì lên Pro, hỏi lại không cộng thêm', () {
      final store = DemoStore()..qrConfirmDelay = Duration.zero;
      final s = store.createCheckout(BillingCycle.monthly, PaymentMethod.bankQr);
      expect(store.checkoutStatus(s.id), CheckoutStatus.paid);
      expect(store.entitlements().isPro, isTrue);
      expect(store.entitlements().source, PlanSource.payment);
      // Hỏi lại vẫn là đã thanh toán, không cộng thêm tháng.
      final until = store.entitlements().expiresAt;
      expect(store.checkoutStatus(s.id), CheckoutStatus.paid);
      expect(store.entitlements().expiresAt, until);
    });

    test('QR: còn chờ ngay sau khi tạo, huỷ thì thành canceled', () {
      final store = DemoStore();
      final s = store.createCheckout(BillingCycle.yearly, PaymentMethod.bankQr);
      expect(s.qrPayload, isNotNull);
      expect(s.amount, 559000);
      expect(store.checkoutStatus(s.id), CheckoutStatus.pending);
      store.cancelCheckout(s.id);
      expect(store.checkoutStatus(s.id), CheckoutStatus.canceled);
    });
  });

  group('EntitlementsNotifier', () {
    late _PendingRepo repo;
    late ProviderContainer container;

    setUp(() {
      repo = _PendingRepo();
      container = ProviderContainer(overrides: [
        subscriptionRepositoryProvider.overrideWithValue(repo),
        authNotifierProvider.overrideWith(_FakeAuth.new),
        currentUserEmailProvider.overrideWith((ref) async => ref.watch(_emailProvider)),
      ]);
      addTearDown(container.dispose);
      container.listen(entitlementsProvider, (_, __) {});
    });

    Future<void> loadInitial(Entitlements e) async {
      await _pump();
      await _pump();
      repo.calls.last.complete(e);
      await container.read(entitlementsProvider.future);
    }

    test('refresh cũ về sau không đè refresh mới', () async {
      await loadInitial(_free());
      final n = container.read(entitlementsProvider.notifier);
      final older = n.refresh();
      final newer = n.refresh();
      repo.calls[2].complete(_pro()); // mới về trước
      await newer;
      repo.calls[1].complete(_free()); // cũ về sau
      await older;
      expect(container.read(entitlementsProvider).requireValue!.isPro, isTrue);
    });

    test('markExhausted huỷ refresh đang bay mang số liệu cũ', () async {
      await loadInitial(_free());
      final n = container.read(entitlementsProvider.notifier);
      final inflight = n.refresh();
      n.markExhausted(AiFeature.photo);
      repo.calls.last.complete(_free());
      await inflight;
      expect(container.read(entitlementsProvider).requireValue!.photoAnalysis.remaining, 0);
    });

    test('refresh của tài khoản cũ không rơi vào tài khoản mới', () async {
      await loadInitial(_pro());
      final n = container.read(entitlementsProvider.notifier);
      final stale = n.refresh();
      container.read(_emailProvider.notifier).state = 'b@x.com';
      await _pump();
      await _pump();
      await _pump();
      repo.calls.last.complete(_free()); // build của tài khoản B
      await container.read(entitlementsProvider.future);
      repo.calls[1].complete(_pro()); // refresh của A về muộn
      await stale;
      expect(container.read(entitlementsProvider).requireValue!.isPro, isFalse);
    });

    test('đổi tài khoản không hiện gói của tài khoản cũ khi đang tải', () async {
      await loadInitial(_pro());
      container.read(_emailProvider.notifier).state = 'b@x.com';
      await _pump();
      await _pump();
      await _pump();
      expect(container.read(entitlementsProvider).valueOrNull, isNull);
      repo.calls.last.complete(_free());
      await container.read(entitlementsProvider.future);
      expect(container.read(entitlementsProvider).requireValue!.isPro, isFalse);
    });
  });

  group('PaymentMethod', () {
    test('chỉ còn QR (MoMo/VNPay ẩn) trên mọi nền tảng', () {
      expect(PaymentMethod.available(), [PaymentMethod.bankQr]);
    });

    test('CheckoutStatus nhận giá trị API viết hoa; QR/ảnh QR parse từ JSON', () {
      expect(CheckoutStatus.fromApi('PAID'), CheckoutStatus.paid);
      expect(CheckoutStatus.fromApi('EXPIRED'), CheckoutStatus.expired);
      expect(CheckoutStatus.fromApi('CANCELED'), CheckoutStatus.canceled);
      expect(CheckoutStatus.fromApi('PENDING'), CheckoutStatus.pending);
      final s = CheckoutSession.fromJson({
        'id': 'x', 'cycle': 'MONTHLY', 'method': 'BANK_QR', 'amount': 49000,
        'expiresAt': '2026-01-01T00:00:00Z', 'qrImageUrl': 'https://img/qr.png',
      });
      expect(s.qrImageUrl, 'https://img/qr.png');
      expect(s.qrPayload, isNull);
    });

    test('demo: tài khoản giả rõ ràng', () {
      final s = DemoStore().createCheckout(BillingCycle.monthly, PaymentMethod.bankQr);
      expect(s.accountNumber, '0000000000');
      expect(s.accountName, 'SNAF DEMO');
    });
  });

  group('AI Coach phản ứng khi đổi gói', () {
    test('Free hết lượt -> lên Pro thì quota/historyLocked được tải lại', () async {
      final store = DemoStore()..qrConfirmDelay = Duration.zero;
      for (var i = 0; i < 5; i++) {
        store.sendCoachMessage('hi $i');
      }
      final container = ProviderContainer(overrides: [
        entitlementsProvider.overrideWith(() => _FixedEntitlements(store.entitlements())),
        coachRepositoryProvider.overrideWithValue(DemoCoachRepository(store)),
      ]);
      addTearDown(container.dispose);
      final sub = container.listen(coachChatNotifierProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(entitlementsProvider.future);
      var coach = await container.read(coachChatNotifierProvider.future);
      expect(coach.limitReached, isTrue);

      final s = store.createCheckout(BillingCycle.monthly, PaymentMethod.bankQr);
      expect(store.checkoutStatus(s.id), CheckoutStatus.paid);
      container.read(entitlementsProvider.notifier).state = AsyncData(store.entitlements());
      await Future<void>.delayed(const Duration(seconds: 2));

      coach = container.read(coachChatNotifierProvider).requireValue;
      expect(coach.limitReached, isFalse);
      expect(coach.dailyLimit, 20);
      expect(coach.historyLocked, isFalse);
    });
  });

  group('Màn Pro & thanh toán hiển thị đủ ở mobile và PC', () {
    for (final (name, size) in [('mobile', const Size(390, 844)), ('pc', const Size(1366, 900))]) {
      testWidgets('ProScreen $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_app(const ProScreen(), _free()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Gói năm'), findsWidgets);
        expect(find.text('Gói tháng'), findsWidgets);

        await tester.tap(find.text('Gói tháng').first);
        await tester.pumpAndSettle();
        expect(find.text('69.000đ'), findsWidgets);
      });

      testWidgets('CheckoutScreen $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
            _app(const CheckoutScreen(initialCycle: BillingCycle.yearly), _free()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Phương thức thanh toán'), findsOneWidget);
        expect(find.textContaining('Thanh toán 559.000đ'), findsOneWidget);
        // Test chạy trên VM (không phải web) → phương thức theo nền tảng test.
        expect(find.byType(PaymentMethodLogo), findsWidgets);
      });
    }
  });
}
