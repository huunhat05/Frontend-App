import '../models/daily_nutrition.dart';
import '../models/meal_entry.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────
//
// Để nối backend thật: viết class mới implement NutritionRepository,
// sau đó đổi dòng `MockNutritionRepository()` trong nutritionRepositoryProvider
// (lib/providers/nutrition_provider.dart) thành impl mới. Không cần sửa widget.

abstract interface class NutritionRepository {
  /// Trả dữ liệu dinh dưỡng của ngày [date].
  /// Impl thật sẽ normalize date về UTC, gọi API GET /nutrition?date=yyyy-MM-dd.
  Future<NutritionDayData> getDayData(DateTime date);
}

// ── Mock implementation ────────────────────────────────────────────────────────
//
// Trả dữ liệu cố định (theo mockup) với delay nhỏ để mô phỏng latency mạng.
// Mock bữa sáng có dữ liệu đầy đủ; các bữa còn lại trống.

class MockNutritionRepository implements NutritionRepository {
  @override
  Future<NutritionDayData> getDayData(DateTime date) async {
    // Giả lập độ trễ network ~60ms
    await Future.delayed(const Duration(milliseconds: 60));
    return _buildMockData();
  }

  NutritionDayData _buildMockData() {
    const breakfast = MealEntry(
      type: MealType.breakfast,
      name: 'Bữa sáng',
      time: '07:30',
      calories: 470,
      fatG: 22.5,
      carbsG: 40.4,
      proteinG: 26.5,
      isFilled: true,
    );

    const lunch = MealEntry(
      type: MealType.lunch,
      name: 'Bữa trưa',
      time: null,
      calories: 0,
      fatG: 0,
      carbsG: 0,
      proteinG: 0,
      isFilled: false,
    );

    const dinner = MealEntry(
      type: MealType.dinner,
      name: 'Bữa tối',
      time: null,
      calories: 0,
      fatG: 0,
      carbsG: 0,
      proteinG: 0,
      isFilled: false,
    );

    const snack = MealEntry(
      type: MealType.snack,
      name: 'Bữa phụ',
      time: null,
      calories: 0,
      fatG: 0,
      carbsG: 0,
      proteinG: 0,
      isFilled: false,
    );

    const meals = [breakfast, lunch, dinner, snack];
    // Tổng tính từ các bữa có dữ liệu (chỉ bữa sáng trong mock này)
    final summary = DailyNutrition.fromMeals(meals);

    return NutritionDayData(summary: summary, meals: meals);
  }
}
