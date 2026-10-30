import '../models/app_status.dart';
import '../models/billing.dart';
import '../models/coach_message.dart';
import '../models/daily_nutrition.dart';
import '../models/entitlements.dart';
import '../models/food_analysis.dart';
import '../models/health_profile.dart';
import '../models/home_summary.dart';
import '../models/meal_entry.dart';
import '../models/suggestion.dart';
import '../repositories/app_status_repository.dart';
import '../repositories/coach_repository.dart';
import '../repositories/home_repository.dart';
import '../repositories/nutrition_repository.dart';
import '../repositories/profile_repository.dart';
import '../repositories/subscription_repository.dart';
import 'demo_store.dart';

// ── Repository cho tài khoản demo ─────────────────────────────────────────────
// Cài đặt đầy đủ các interface repository trên DemoStore, không gọi backend.
// Provider tương ứng chọn Demo* thay cho Dio* khi demoSessionProvider == true
// (xem providers/demo_provider.dart).

const _fakeLatency = Duration(milliseconds: 250);

Future<T> _fake<T>(T Function() compute) async {
  await Future.delayed(_fakeLatency);
  return compute();
}

// ── Nutrition ─────────────────────────────────────────────────────────────────

class DemoNutritionRepository implements NutritionRepository {
  DemoNutritionRepository(this._store);

  final DemoStore _store;

  @override
  Future<NutritionDayData> getDayData(DateTime date) =>
      _fake(() => _store.dayData(date));

  @override
  Future<NutritionMonthData> getMonthData(DateTime month) =>
      _fake(() => _store.monthData(month));

  @override
  Future<FoodAnalysisResult> analyzeImage(
    String path, {
    String? note,
    MealType? mealType,
  }) async {
    // Giả lập AI phân tích mất vài giây
    await Future.delayed(const Duration(milliseconds: 1500));
    return _store.analyzeImage(mealType: mealType);
  }

  @override
  Future<MealScore?> scoreMeal({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag>? flags,
    int? aiQuality,
  }) {
    return _fake(() => _store.computeDemoScore(
          mealType: mealType,
          items: items,
          flags: flags ?? const [],
          aiQuality: aiQuality,
        ));
  }

  @override
  Future<SuggestionsResult> getSuggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  }) {
    return _fake(() => _store.suggestions(
          date: date,
          mealType: mealType,
          refresh: refresh,
        ));
  }

  @override
  Future<MealEntry> addMealItem({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required MealItemInput item,
    String? source,
    String? imageKey,
    String? idempotencyKey,
  }) {
    return addMealItems(
      date: date,
      mealType: mealType,
      eatenTime: eatenTime,
      note: note,
      items: [item],
      source: source,
      imageKey: imageKey,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<MealEntry> addMealItems({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required List<MealItemInput> items,
    String? source,
    String? imageKey,
    List<MealFlag> flags = const [],
    int? aiQuality,
    String? idempotencyKey,
  }) {
    return _fake(() => _store.addItems(
          date: date,
          mealType: mealType,
          eatenTime: eatenTime,
          note: note,
          items: items,
          flags: flags,
          aiQuality: aiQuality,
        ));
  }

  @override
  Future<MealEntry> updateMeal({
    required String mealId,
    String? eatenTime,
    String? note,
  }) =>
      _fake(() => _store.updateMeal(mealId, eatenTime: eatenTime, note: note));

  @override
  Future<MealEntry> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  }) =>
      _fake(() => _store.updateItem(mealId, itemId, item));

  @override
  Future<MealEntry> deleteMealItem({
    required String mealId,
    required String itemId,
  }) =>
      _fake(() => _store.deleteItem(mealId, itemId));

  @override
  Future<void> deleteMeal(String mealId) =>
      _fake(() => _store.deleteMeal(mealId));

  @override
  Future<List<FrequentFood>> getFrequentFoods({int limit = 6}) =>
      _fake(() => _store.frequentFoods(limit));
}

// ── Profile ───────────────────────────────────────────────────────────────────

class DemoProfileRepository implements ProfileRepository {
  DemoProfileRepository(this._store);

  final DemoStore _store;

  @override
  Future<HealthProfile> getProfile() => _fake(() => _store.profile);

  @override
  Future<HealthProfile> updateProfile(ProfileUpdateInput input) =>
      _fake(() => _store.updateProfile(input));

  @override
  Future<WeightLogEntry> updateWeight(DateTime date, double weightKg) =>
      _fake(() => _store.updateWeight(date, weightKg));
}

// ── AI Coach ──────────────────────────────────────────────────────────────────

class DemoCoachRepository implements CoachRepository {
  DemoCoachRepository(this._store);

  final DemoStore _store;

  @override
  Future<CoachMessagesPage> getMessages({String? before, int limit = 30}) =>
      _fake(() => _store.coachMessages(before: before, limit: limit));

  @override
  Future<SendCoachMessageResult> sendMessage(String content) async {
    // Giả lập AI trả lời mất khoảng 1 giây.
    await Future.delayed(const Duration(milliseconds: 900));
    return _store.sendCoachMessage(content);
  }

  @override
  Future<void> clearHistory() => _fake(() => _store.clearCoachHistory());
}

// ── Gói Pro ───────────────────────────────────────────────────────────────────

class DemoSubscriptionRepository implements SubscriptionRepository {
  DemoSubscriptionRepository(this._store);

  final DemoStore _store;

  @override
  Future<Entitlements> getEntitlements() => _fake(_store.entitlements);

  /// Demo: giá niêm yết, không có ưu đãi.
  @override
  Future<PlanPricing> getPlans() => _fake(() => PlanPricing.fallback);

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      _fake(() => _store.createCheckout(cycle, method));

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) =>
      _fake(() => _store.checkoutStatus(id));

  @override
  Future<CheckoutStatus> cancelCheckout(String id) => _fake(() {
        final status = _store.checkoutStatus(id);
        if (status != CheckoutStatus.pending) return status;
        _store.cancelCheckout(id);
        return CheckoutStatus.canceled;
      });
}

// ── App status ────────────────────────────────────────────────────────────────

/// Demo: không bảo trì, không update, không thông báo.
class DemoHomeRepository implements HomeRepository {
  DemoHomeRepository(this._store);

  final DemoStore _store;

  @override
  Future<HomeSummary> getSummary(DateTime today) =>
      _fake(() => _store.homeSummary(today));
}

class DemoAppStatusRepository implements AppStatusRepository {
  const DemoAppStatusRepository();

  @override
  Future<AppStatus> fetchStatus({String? currentVersion}) async =>
      AppStatus.benign();
}
