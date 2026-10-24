import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/billing.dart';
import '../data/models/entitlements.dart';
import '../data/repositories/subscription_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

// ── Repository provider ────────────────────────────────────────────────────────

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoSubscriptionRepository(ref.watch(demoStoreProvider));
  }
  return DioSubscriptionRepository(ref.read(apiClientProvider));
});

// ── Giá gói ───────────────────────────────────────────────────────────────────

/// Giá gói theo user (có thể đang giảm lần nạp đầu). autoDispose: rời màn Pro
/// là bỏ cache, mở lại là gọi API mới — admin bật/tắt ưu đãi thì lần mở kế tiếp
/// thấy ngay. Lỗi (backend cũ, mất mạng) → giá niêm yết.
final planPricingProvider = FutureProvider.autoDispose<PlanPricing>((ref) async {
  final repo = ref.watch(subscriptionRepositoryProvider);
  try {
    return await repo.getPlans();
  } catch (_) {
    return PlanPricing.fallback;
  }
});

// ── Gói hiện tại ──────────────────────────────────────────────────────────────

/// Gói Free/Pro + hạn mức hôm nay. null khi chưa đăng nhập.
///
/// Giống ProfileNotifier: watch auth để đổi tài khoản là tải lại, không giữ
/// gói của tài khoản trước. Lỗi mạng KHÔNG chặn app — UI coi như chưa biết gói
/// (valueOrNull == null) và để backend tự chặn khi gọi API.
final entitlementsProvider =
    AsyncNotifierProvider<EntitlementsNotifier, Entitlements?>(
        EntitlementsNotifier.new);

class EntitlementsNotifier extends AsyncNotifier<Entitlements?> {
  /// Số thứ tự "đời" dữ liệu: tăng mỗi lần build/refresh/markExhausted/dispose.
  /// Kết quả bất đồng bộ chỉ được ghi nếu số này còn nguyên → refresh cũ không
  /// đè kết quả mới, refresh của tài khoản A không rơi vào tài khoản B.
  int _generation = 0;

  /// Tài khoản (email) của giá trị đang giữ trong state; null = chưa có.
  String? _loadedAccount;

  /// Lần build kế tiếp phải bỏ giá trị cũ (đã đổi tài khoản).
  bool _dropPrevious = false;

  @override
  Future<Entitlements?> build() async {
    // KHÔNG đặt state = AsyncLoading: Riverpod tự giữ giá trị cũ khi rebuild
    // (AsyncLoading.copyWithPrevious) nên PlanCard/"Nâng cấp" không nháy khi
    // auth đổi trạng thái.
    final gen = ++_generation;
    if (_dropPrevious) {
      _dropPrevious = false;
      state = const AsyncLoading();
    }
    ref.onDispose(() => _generation++);
    ref.watch(subscriptionRepositoryProvider);
    final isAuth = await ref.watch(authNotifierProvider.future);
    if (!isAuth) {
      _loadedAccount = null;
      return null;
    }
    final account = await ref.watch(currentUserEmailProvider.future);
    if (_loadedAccount != null && _loadedAccount != account) {
      // Đổi sang tài khoản khác: Riverpod đang giữ gói của tài khoản cũ làm
      // giá trị trước đó. Không set state được giữa chừng build, nên đánh dấu
      // rồi build lại — lần build sau xoá giá trị cũ ngay từ đầu.
      _loadedAccount = null;
      _dropPrevious = true;
      Future.microtask(() {
        if (gen == _generation) ref.invalidateSelf();
      });
      return null;
    }
    final fresh = await ref.read(subscriptionRepositoryProvider).getEntitlements();
    if (gen == _generation) _loadedAccount = account;
    return fresh;
  }

  /// Tải lại ngầm (sau khi dùng 1 lượt AI, sau thanh toán...). Lỗi thì giữ
  /// giá trị cũ.
  Future<void> refresh() async {
    final gen = ++_generation;
    try {
      final fresh = await ref.read(subscriptionRepositoryProvider).getEntitlements();
      if (gen != _generation) return; // có refresh mới hơn / đã đổi tài khoản
      state = AsyncData(fresh);
    } catch (_) {}
  }

  /// Đánh dấu hết lượt ngay khi backend trả 429 — UI khoá nút không cần chờ refresh.
  void markExhausted(AiFeature feature) {
    final current = state.valueOrNull;
    if (current == null) return;
    // Refresh đang bay có thể mang số liệu trước 429 → huỷ kết quả của nó.
    _generation++;
    Quota exhaust(Quota q) => Quota(limit: q.limit, used: q.limit, remaining: 0);
    state = AsyncData(switch (feature) {
      AiFeature.photo => current.copyWith(photoAnalysis: exhaust(current.photoAnalysis)),
      AiFeature.suggestion => current.copyWith(suggestion: exhaust(current.suggestion)),
      AiFeature.coach => current.copyWith(coach: exhaust(current.coach)),
    });
  }
}

enum AiFeature { photo, suggestion, coach }
