import 'meal_entry.dart';

/// Tóm tắt dinh dưỡng tổng cộng trong ngày (tổng từ tất cả bữa đã ghi nhận).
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

  /// Tính tổng trực tiếp từ danh sách bữa ăn.
  factory DailyNutrition.fromMeals(List<MealEntry> meals) {
    return DailyNutrition(
      calories: meals.fold(0.0, (s, m) => s + m.calories),
      fatG: meals.fold(0.0, (s, m) => s + m.fatG),
      carbsG: meals.fold(0.0, (s, m) => s + m.carbsG),
      proteinG: meals.fold(0.0, (s, m) => s + m.proteinG),
    );
  }

  @override
  String toString() =>
      'DailyNutrition(${calories.toStringAsFixed(0)} kcal, fat=${fatG}g, carbs=${carbsG}g, protein=${proteinG}g)';
}

/// Gộp tóm tắt ngày + danh sách bữa ăn để truyền qua các layer trong app.
/// Repository trả về object này; widget chỉ đọc, không mutate.
class NutritionDayData {
  final DailyNutrition summary;
  final List<MealEntry> meals;

  const NutritionDayData({
    required this.summary,
    required this.meals,
  });
}
