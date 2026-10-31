import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/food_analysis.dart';
import '../data/models/meal_entry.dart';
import '../data/models/suggestion.dart';
import 'home_provider.dart';
import 'nutrition_provider.dart';
import 'profile_provider.dart';

/// Thao tác ghi/đọc dữ liệu dinh dưỡng mà UI cần. Màn hình gọi qua đây thay vì
/// cầm repository trực tiếp, để việc làm mới Home / lịch tháng / Thống kê sau
/// mỗi thay đổi nằm một chỗ.
final nutritionActionsProvider = Provider<NutritionActions>(NutritionActions.new);

class NutritionActions {
  NutritionActions(this._ref);

  final Ref _ref;

  /// Làm mới mọi nơi hiển thị dữ liệu của [date]: Home, lịch tháng và ngày
  /// đang xem ở Thống kê (nếu trùng [date]).
  Future<void> refreshAfterChange(DateTime date) async {
    _ref.invalidate(homeSummaryProvider);
    _ref.invalidate(homeDayMapProvider);
    _ref.invalidate(nutritionMonthProvider);
    await _ref.read(nutritionDayNotifierProvider.notifier).refreshIfSelected(date);
  }

  /// POST /meals. Không tự làm mới — người gọi quyết định qua
  /// [refreshAfterChange] (thường sau khi kiểm tra phiên còn hiệu lực).
  Future<MealEntry> addMealItems({
    required DateTime date,
    required MealType mealType,
    required List<MealItemInput> items,
    String? source,
    String? imageKey,
    List<MealFlag> flags = const [],
    int? aiQuality,
    String? idempotencyKey,
  }) {
    return _ref.read(nutritionRepositoryProvider).addMealItems(
          date: date,
          mealType: mealType,
          items: items,
          source: source,
          imageKey: imageKey,
          flags: flags,
          aiQuality: aiQuality,
          idempotencyKey: idempotencyKey,
        );
  }

  Future<MealScore?> scoreMeal({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag>? flags,
    int? aiQuality,
  }) {
    return _ref.read(nutritionRepositoryProvider).scoreMeal(
          mealType: mealType,
          items: items,
          flags: flags,
          aiQuality: aiQuality,
        );
  }

  Future<SuggestionsResult> getSuggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  }) {
    return _ref.read(nutritionRepositoryProvider).getSuggestions(
          date: date,
          mealType: mealType,
          refresh: refresh,
        );
  }

  /// Ghi cân nặng ngày [date] rồi làm mới hồ sơ (cân nặng hồ sơ có thể đổi)
  /// cùng các màn hiển thị ngày đó.
  Future<void> updateWeight(DateTime date, double kg) async {
    await _ref.read(profileRepositoryProvider).updateWeight(date, kg);
    _ref.read(profileNotifierProvider.notifier).refresh().ignore();
    refreshAfterChange(date).ignore();
  }
}
