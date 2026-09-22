import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/daily_nutrition.dart';
import '../data/models/meal_entry.dart';
import '../data/repositories/nutrition_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

part 'nutrition_provider.g.dart';

// ── Repository provider ────────────────────────────────────────────────────────

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoNutritionRepository(ref.watch(demoStoreProvider));
  }
  final apiClient = ref.read(apiClientProvider);
  return DioNutritionRepository(apiClient);
});

// ── State cho màn tracking dinh dưỡng ─────────────────────────────────────────

/// Trạng thái giao diện của tab Stats: ngày đang chọn + dữ liệu dinh dưỡng.
/// viewMode (Ngày/Tháng) được quản lý cục bộ trong widget vì không ảnh hưởng
/// đến việc tải dữ liệu (Tháng hiện là placeholder).
class NutritionDayState {
  final DateTime selectedDate;
  final NutritionDayData dayData;

  const NutritionDayState({
    required this.selectedDate,
    required this.dayData,
  });

  NutritionDayState copyWith({
    DateTime? selectedDate,
    NutritionDayData? dayData,
  }) {
    return NutritionDayState(
      selectedDate: selectedDate ?? this.selectedDate,
      dayData: dayData ?? this.dayData,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

@riverpod
class NutritionDayNotifier extends _$NutritionDayNotifier {
  @override
  Future<NutritionDayState> build() async {
    final repo = ref.read(nutritionRepositoryProvider);
    final today = DateTime.now();
    final dayData = await repo.getDayData(today);
    return NutritionDayState(selectedDate: today, dayData: dayData);
  }

  /// Chọn ngày mới và tải dữ liệu tương ứng.
  /// Không set AsyncLoading trước await để tránh nhấp nháy chip/header.
  Future<void> selectDate(DateTime date) async {
    final repo = ref.read(nutritionRepositoryProvider);
    final dayData = await repo.getDayData(date);
    state = AsyncData(
      NutritionDayState(selectedDate: date, dayData: dayData),
    );
  }

  /// Tải lại ngày đang chọn — gọi sau mọi thay đổi (thêm/sửa/xoá món).
  Future<void> refreshSelectedDate() async {
    final current = state.valueOrNull;
    final date = current?.selectedDate ?? DateTime.now();
    final repo = ref.read(nutritionRepositoryProvider);
    final dayData = await repo.getDayData(date);
    state = AsyncData(NutritionDayState(selectedDate: date, dayData: dayData));
  }

  /// Thêm 1 món vào bữa [mealType] của ngày đang chọn, rồi refresh ngày đó.
  /// [eatenTime] chỉ nên truyền khi bữa chưa có giờ VÀ ngày đang chọn là hôm
  /// nay (theo "Luồng Flutter" trong contract) — quyết định này do caller làm.
  Future<void> addMealItem({
    required MealType mealType,
    String? eatenTime,
    required MealItemInput item,
  }) async {
    final current = state.valueOrNull;
    final date = current?.selectedDate ?? DateTime.now();
    final repo = ref.read(nutritionRepositoryProvider);
    await repo.addMealItem(
      date: date,
      mealType: mealType,
      eatenTime: eatenTime,
      item: item,
    );
    await refreshSelectedDate();
  }

  Future<void> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  }) async {
    final repo = ref.read(nutritionRepositoryProvider);
    await repo.updateMealItem(mealId: mealId, itemId: itemId, item: item);
    await refreshSelectedDate();
  }

  Future<void> deleteMealItem({
    required String mealId,
    required String itemId,
  }) async {
    final repo = ref.read(nutritionRepositoryProvider);
    await repo.deleteMealItem(mealId: mealId, itemId: itemId);
    await refreshSelectedDate();
  }

  /// Refresh ngày [date] nếu đó đúng là ngày đang được xem — dùng sau khi
  /// một màn khác (vd kết quả phân tích AI) lưu dữ liệu cho ngày này, để
  /// tránh tải lại nhầm ngày đang hiển thị.
  Future<void> refreshIfSelected(DateTime date) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final selected = current.selectedDate;
    final isSameDay = selected.year == date.year &&
        selected.month == date.month &&
        selected.day == date.day;
    if (isSameDay) {
      await refreshSelectedDate();
    }
  }
}
