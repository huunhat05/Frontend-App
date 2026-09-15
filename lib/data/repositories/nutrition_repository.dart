import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/daily_nutrition.dart';
import '../models/meal_entry.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class NutritionRepository {
  /// GET /nutrition?date=yyyy-MM-dd — trả dữ liệu dinh dưỡng của ngày [date].
  Future<NutritionDayData> getDayData(DateTime date);

  /// POST /meals — thêm 1 món vào bữa [mealType] của ngày [date] (tạo bữa nếu
  /// chưa có). [eatenTime] định dạng `HH:mm`, chỉ gửi khi cần set/ghi đè giờ ăn.
  Future<MealEntry> addMealItem({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required MealItemInput item,
  });

  /// PATCH /meals/{mealId} — cập nhật giờ ăn/ghi chú của một bữa đã tồn tại.
  Future<MealEntry> updateMeal({
    required String mealId,
    String? eatenTime,
    String? note,
  });

  /// PUT /meals/{mealId}/items/{itemId} — sửa một món ăn.
  Future<MealEntry> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  });

  /// DELETE /meals/{mealId}/items/{itemId} — xoá một món ăn. Nếu hết món,
  /// backend xoá luôn bữa và trả slot trống (id null).
  Future<MealEntry> deleteMealItem({
    required String mealId,
    required String itemId,
  });

  /// DELETE /meals/{mealId} — xoá toàn bộ bữa ăn.
  Future<void> deleteMeal(String mealId);
}

/// Định dạng ngày local `yyyy-MM-dd` theo đúng quy ước contract (server không
/// convert timezone — client tự chịu trách nhiệm gửi đúng ngày local).
String formatApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

// ── Dio-backed implementation ─────────────────────────────────────────────────

class DioNutritionRepository implements NutritionRepository {
  DioNutritionRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  @override
  Future<NutritionDayData> getDayData(DateTime date) async {
    try {
      final resp = await _dio.get(
        '/nutrition',
        queryParameters: {'date': formatApiDate(date)},
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => NutritionDayData.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<MealEntry> addMealItem({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required MealItemInput item,
  }) async {
    try {
      final resp = await _dio.post(
        '/meals',
        data: {
          'date': formatApiDate(date),
          'mealType': mealType.apiValue,
          if (eatenTime != null) 'eatenTime': eatenTime,
          if (note != null) 'note': note,
          'items': [item.toJson()],
        },
      );
      return _mealFromResponse(resp);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<MealEntry> updateMeal({
    required String mealId,
    String? eatenTime,
    String? note,
  }) async {
    try {
      final resp = await _dio.patch(
        '/meals/$mealId',
        data: {'eatenTime': eatenTime, 'note': note},
      );
      return _mealFromResponse(resp);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<MealEntry> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  }) async {
    try {
      final resp = await _dio.put(
        '/meals/$mealId/items/$itemId',
        data: item.toJson(),
      );
      return _mealFromResponse(resp);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<MealEntry> deleteMealItem({
    required String mealId,
    required String itemId,
  }) async {
    try {
      final resp = await _dio.delete('/meals/$mealId/items/$itemId');
      return _mealFromResponse(resp);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<void> deleteMeal(String mealId) async {
    try {
      await _dio.delete('/meals/$mealId');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  MealEntry _mealFromResponse(Response resp) {
    final data = resp.data as Map<String, dynamic>;
    final apiResponse = ApiResponse.fromJson(
      data,
      (json) => MealEntry.fromJson(json as Map<String, dynamic>),
    );
    return apiResponse.result!;
  }
}

// ── Mock implementation ────────────────────────────────────────────────────────
//
// Giữ lại để tham khảo/offline dev. Không còn được dùng bởi
// nutritionRepositoryProvider (đã trỏ sang DioNutritionRepository).
// Trả dữ liệu cố định (theo mockup) với delay nhỏ để mô phỏng latency mạng.
// Mock bữa sáng có dữ liệu đầy đủ; các bữa còn lại trống.

class MockNutritionRepository implements NutritionRepository {
  @override
  Future<NutritionDayData> getDayData(DateTime date) async {
    // Giả lập độ trễ network ~60ms
    await Future.delayed(const Duration(milliseconds: 60));
    return _buildMockData(date);
  }

  @override
  Future<MealEntry> addMealItem({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required MealItemInput item,
  }) async {
    throw UnimplementedError('MockNutritionRepository không hỗ trợ ghi dữ liệu.');
  }

  @override
  Future<MealEntry> updateMeal({
    required String mealId,
    String? eatenTime,
    String? note,
  }) async {
    throw UnimplementedError('MockNutritionRepository không hỗ trợ ghi dữ liệu.');
  }

  @override
  Future<MealEntry> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  }) async {
    throw UnimplementedError('MockNutritionRepository không hỗ trợ ghi dữ liệu.');
  }

  @override
  Future<MealEntry> deleteMealItem({
    required String mealId,
    required String itemId,
  }) async {
    throw UnimplementedError('MockNutritionRepository không hỗ trợ ghi dữ liệu.');
  }

  @override
  Future<void> deleteMeal(String mealId) async {
    throw UnimplementedError('MockNutritionRepository không hỗ trợ ghi dữ liệu.');
  }

  NutritionDayData _buildMockData(DateTime date) {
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

    return NutritionDayData(date: date, summary: summary, meals: meals);
  }
}
