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
