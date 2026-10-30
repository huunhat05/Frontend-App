import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/daily_nutrition.dart';
import '../models/food_analysis.dart';
import '../models/meal_entry.dart';
import '../models/suggestion.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class NutritionRepository {
  /// GET /nutrition?date=yyyy-MM-dd — trả dữ liệu dinh dưỡng của ngày [date].
  Future<NutritionDayData> getDayData(DateTime date);

  /// GET /nutrition/month?month=yyyy-MM — tổng quan cả tháng chứa [month].
  /// Ngày ngoài phạm vi gói Free trả về `locked` (không ném pro_required).
  Future<NutritionMonthData> getMonthData(DateTime month);

  /// POST /meals/analyze — gửi ảnh món ăn (multipart, field `image`) để AI
  /// phân tích. Có thể mất 5-15s nên dùng receiveTimeout riêng, dài hơn mặc
  /// định của [ApiClient]. Ném [ApiException] nếu thất bại (xem các mã lỗi
  /// trong contract: invalid_image, ai_daily_limit_exceeded,
  /// ai_not_configured, ai_analysis_failed).
  /// [note]: ghi chú tùy chọn của user cho AI (tối đa 200 ký tự), null/rỗng thì không gửi.
  /// [mealType]: loại bữa tùy chọn — thiếu thì backend tự suy theo giờ VN.
  Future<FoodAnalysisResult> analyzeImage(
    String path, {
    String? note,
    MealType? mealType,
  });

  /// POST /meals/score — chấm lại điểm bữa ăn khi user sửa/xoá/thêm món hoặc
  /// đổi loại bữa ở màn kết quả phân tích (không tốn lượt AI, deterministic).
  /// Trả null nếu user chưa có targets (hồ sơ chưa đủ).
  /// [aiQuality]: điểm chất lượng (0-15) AI chấm lúc phân tích ảnh — truyền
  /// lại để QUALITY dùng điểm AI thay vì suy từ flags (xem contract §4).
  Future<MealScore?> scoreMeal({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag>? flags,
    int? aiQuality,
  });

  /// GET /nutrition/suggestions — gợi ý món còn thiếu cho bữa [mealType] của
  /// ngày [date]. [refresh]=true bỏ qua cache (tốn lượt AI).
  Future<SuggestionsResult> getSuggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  });

  /// POST /meals — thêm 1 món vào bữa [mealType] của ngày [date] (tạo bữa nếu
  /// chưa có). [eatenTime] định dạng `HH:mm`, chỉ gửi khi cần set/ghi đè giờ ăn.
  Future<MealEntry> addMealItem({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required MealItemInput item,
    String? source,
    String? imageKey,
    String? idempotencyKey,
  });

  /// POST /meals — thêm nhiều món cùng lúc vào bữa [mealType] của ngày [date]
  /// (tạo bữa nếu chưa có). Dùng cho luồng lưu kết quả phân tích AI.
  /// [source] ('MANUAL'|'AI') và [imageKey] là optional theo contract.
  /// [flags] = nhãn AI từ kết quả phân tích — lưu theo món để chấm điểm bữa đã lưu.
  /// [aiQuality] = điểm chất lượng (0-15) AI chấm — gán cho MỌI món trong
  /// request (giống [flags]), null thì không gửi.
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

  /// GET /meals/frequent?limit= — món hay ăn (ghi từ 2 lần trong 60 ngày gần
  /// nhất, gói Free giới hạn theo số ngày lịch sử), nhiều lần nhất lên trước.
  Future<List<FrequentFood>> getFrequentFoods({int limit = 6});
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
  Future<NutritionMonthData> getMonthData(DateTime month) async {
    try {
      final resp = await _dio.get(
        '/nutrition/month',
        queryParameters: {'month': DateFormat('yyyy-MM').format(month)},
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => NutritionMonthData.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<FoodAnalysisResult> analyzeImage(
    String path, {
    String? note,
    MealType? mealType,
  }) async {
    try {
      // Tách theo cả dấu '/' lẫn dấu backslash để không phụ thuộc dart:io.
      final fileName = path.split(RegExp(r'[/\\]')).last;
      final MultipartFile imagePart =
          await MultipartFile.fromFile(path, filename: fileName);
      final formData = FormData.fromMap({
        'image': imagePart,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        if (mealType != null) 'mealType': mealType.apiValue,
      });
      final resp = await _dio.post(
        '/meals/analyze',
        data: formData,
        // AI thường 3-8s, nhưng backend có thể gọi lại Gemini khi lỗi (tối đa
        // ~40s) rồi còn chấm điểm/upload ảnh — chờ lâu hơn backend.
        options: Options(receiveTimeout: const Duration(seconds: 75)),
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => FoodAnalysisResult.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<MealScore?> scoreMeal({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag>? flags,
    int? aiQuality,
  }) async {
    try {
      final resp = await _dio.post(
        '/meals/score',
        data: {
          'mealType': mealType.apiValue,
          'items': items.map((e) => e.toJson()).toList(),
          if (flags != null) 'flags': flags.map((e) => e.apiValue).toList(),
          if (aiQuality != null) 'aiQuality': aiQuality,
        },
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => MealScore.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<SuggestionsResult> getSuggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  }) async {
    try {
      final resp = await _dio.get(
        '/nutrition/suggestions',
        queryParameters: {
          'date': formatApiDate(date),
          if (mealType != null) 'mealType': mealType.apiValue,
          if (refresh) 'refresh': true,
        },
        // Cache miss thì backend gọi Gemini (có thể gọi lại khi lỗi, tối đa
        // ~40s) — dài hơn timeout mặc định 15s.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => SuggestionsResult.fromJson(json as Map<String, dynamic>),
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
  }) async {
    try {
      final resp = await _dio.post(
        '/meals',
        options: Options(headers: {
          if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
        }),
        data: {
          'date': formatApiDate(date),
          'mealType': mealType.apiValue,
          if (eatenTime != null) 'eatenTime': eatenTime,
          if (note != null) 'note': note,
          if (source != null) 'source': source,
          if (imageKey != null) 'imageKey': imageKey,
          if (flags.isNotEmpty) 'flags': flags.map((f) => f.apiValue).toList(),
          if (aiQuality != null) 'aiQuality': aiQuality,
          'items': items.map((e) => e.toJson()).toList(),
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

  @override
  Future<List<FrequentFood>> getFrequentFoods({int limit = 6}) async {
    try {
      final resp = await _dio.get(
        '/meals/frequent',
        queryParameters: {'limit': limit},
      );
      final apiResponse = ApiResponse.fromJson(
        resp.data as Map<String, dynamic>,
        (json) => (json as List<dynamic>? ?? const [])
            .map((e) => FrequentFood.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      return apiResponse.result ?? const [];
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
