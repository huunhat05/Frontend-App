import 'health_profile.dart';
import 'meal_entry.dart';

/// Tóm tắt dinh dưỡng tổng cộng trong ngày (tổng từ tất cả bữa đã ghi nhận).
/// Cùng shape với `MacroTotals` trong contract.
class DailyNutrition {
  /// Tổng calo (kcal).
  final double calories;

  /// Tổng chất béo (g).
  final double fatG;

  /// Tổng tinh bột / carbohydrate (g).
  final double carbsG;

  /// Tổng protein (g).
  final double proteinG;

  const DailyNutrition({
    required this.calories,
    required this.fatG,
    required this.carbsG,
    required this.proteinG,
  });

  /// Tính tổng trực tiếp từ danh sách bữa ăn (dùng cho mock repository).
  factory DailyNutrition.fromMeals(List<MealEntry> meals) {
    return DailyNutrition(
      calories: meals.fold(0.0, (s, m) => s + m.calories),
      fatG: meals.fold(0.0, (s, m) => s + m.fatG),
      carbsG: meals.fold(0.0, (s, m) => s + m.carbsG),
      proteinG: meals.fold(0.0, (s, m) => s + m.proteinG),
    );
  }

  factory DailyNutrition.fromJson(Map<String, dynamic> json) {
    return DailyNutrition(
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  String toString() =>
      'DailyNutrition(${calories.toStringAsFixed(0)} kcal, fat=${fatG}g, carbs=${carbsG}g, protein=${proteinG}g)';
}

/// Gộp tóm tắt ngày + danh sách bữa ăn để truyền qua các layer trong app.
/// Repository trả về object này; widget chỉ đọc, không mutate.
class NutritionDayData {
  final DateTime date;
  final DailyNutrition summary;
  final List<MealEntry> meals;

  /// Mục tiêu dinh dưỡng theo hồ sơ hiện tại — null nếu hồ sơ chưa hoàn thiện.
  final NutritionTargets? targets;

  /// Cân nặng ghi nhận đúng ngày này — null nếu chưa nhập (không fallback).
  final double? weightKg;

  const NutritionDayData({
    required this.date,
    required this.summary,
    required this.meals,
    this.targets,
    this.weightKg,
  });

  factory NutritionDayData.fromJson(Map<String, dynamic> json) {
    final mealsJson = json['meals'] as List<dynamic>? ?? const [];
    return NutritionDayData(
      date: DateTime.parse(json['date'] as String),
      summary: DailyNutrition.fromJson(
        json['totals'] as Map<String, dynamic>? ?? const {},
      ),
      meals: mealsJson
          .map((e) => MealEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      targets: json['targets'] != null
          ? NutritionTargets.fromJson(json['targets'] as Map<String, dynamic>)
          : null,
      weightKg: (json['weightKg'] as num?)?.toDouble(),
    );
  }
}

/// Tóm tắt 1 ngày trong tổng quan tháng (GET /nutrition/month).
class MonthDaySummary {
  final DateTime date;

  /// Tổng dinh dưỡng của ngày — null khi [locked].
  final DailyNutrition? totals;

  /// Số bữa có món trong ngày (0-4).
  final int mealCount;
  final double? weightKg;

  /// true = ngoài phạm vi lịch sử của gói Free.
  final bool locked;

  const MonthDaySummary({
    required this.date,
    this.totals,
    this.mealCount = 0,
    this.weightKg,
    this.locked = false,
  });

  bool get hasData => !locked && mealCount > 0;

  factory MonthDaySummary.fromJson(Map<String, dynamic> json) {
    return MonthDaySummary(
      date: DateTime.parse(json['date'] as String),
      totals: json['totals'] != null
          ? DailyNutrition.fromJson(json['totals'] as Map<String, dynamic>)
          : null,
      mealCount: (json['mealCount'] as num?)?.toInt() ?? 0,
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      locked: json['locked'] as bool? ?? false,
    );
  }
}

/// Tổng quan dinh dưỡng của 1 tháng: đủ mọi ngày + tổng/trung bình.
class NutritionMonthData {
  /// Ngày 1 của tháng.
  final DateTime month;
  final NutritionTargets? targets;

  /// Số ngày có ghi ít nhất 1 món.
  final int loggedDays;
  final DailyNutrition totals;

  /// Trung bình mỗi ngày CÓ GHI.
  final DailyNutrition average;
  final List<MonthDaySummary> days;

  const NutritionMonthData({
    required this.month,
    required this.targets,
    required this.loggedDays,
    required this.totals,
    required this.average,
    required this.days,
  });

  /// Dựng từ danh sách ngày (dùng cho dữ liệu demo) — tự tính tổng/trung bình.
  factory NutritionMonthData.fromDays({
    required DateTime month,
    required NutritionTargets? targets,
    required List<MonthDaySummary> days,
  }) {
    final logged = days.where((d) => d.hasData).toList();
    double sum(double Function(DailyNutrition) pick) =>
        logged.fold(0.0, (s, d) => s + pick(d.totals!));
    final totals = DailyNutrition(
      calories: sum((t) => t.calories),
      fatG: sum((t) => t.fatG),
      carbsG: sum((t) => t.carbsG),
      proteinG: sum((t) => t.proteinG),
    );
    final n = logged.length;
    return NutritionMonthData(
      month: DateTime(month.year, month.month),
      targets: targets,
      loggedDays: n,
      totals: totals,
      average: n == 0
          ? const DailyNutrition(calories: 0, fatG: 0, carbsG: 0, proteinG: 0)
          : DailyNutrition(
              calories: totals.calories / n,
              fatG: totals.fatG / n,
              carbsG: totals.carbsG / n,
              proteinG: totals.proteinG / n,
            ),
      days: days,
    );
  }

  factory NutritionMonthData.fromJson(Map<String, dynamic> json) {
    final parts = (json['month'] as String).split('-');
    final daysJson = json['days'] as List<dynamic>? ?? const [];
    return NutritionMonthData(
      month: DateTime(int.parse(parts[0]), int.parse(parts[1])),
      targets: json['targets'] != null
          ? NutritionTargets.fromJson(json['targets'] as Map<String, dynamic>)
          : null,
      loggedDays: (json['loggedDays'] as num?)?.toInt() ?? 0,
      totals: DailyNutrition.fromJson(
        json['totals'] as Map<String, dynamic>? ?? const {},
      ),
      average: DailyNutrition.fromJson(
        json['average'] as Map<String, dynamic>? ?? const {},
      ),
      days: daysJson
          .map((e) => MonthDaySummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
