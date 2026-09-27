import 'meal_entry.dart';

/// Kết quả phân tích ảnh món ăn từ AI (POST /meals/analyze).
class FoodAnalysisResult {
  /// false nếu AI không nhận diện được món ăn trong ảnh.
  final bool food;

  /// Mô tả ngắn của AI (luôn có, kể cả khi [food] == false).
  final String description;

  /// Key ảnh đã lưu ở backend — truyền lại nguyên vẹn khi POST /meals.
  final String? imageKey;

  /// Các món ăn nhận diện được — rỗng nếu [food] == false.
  final List<FoodAnalysisItem> items;

  /// Cờ đặc điểm bữa ăn do AI gán (tập giá trị cố định — xem [MealFlag]).
  /// Rỗng nếu backend cũ chưa hỗ trợ hoặc AI không trả về.
  final List<MealFlag> flags;

  /// Nhận xét ngắn 1 câu của AI, thân thiện — null nếu backend cũ/không có.
  final String? comment;

  /// Loại bữa đã dùng để chấm điểm (param gửi lên hoặc backend tự suy ra).
  final MealType? mealType;

  /// Điểm chấm bữa ăn — null nếu food=false, hồ sơ chưa đủ targets, hoặc
  /// backend cũ chưa hỗ trợ trường này.
  final MealScore? score;

  /// Điểm chất lượng (0-15) AI chấm cho món — null nếu food=false hoặc
  /// backend cũ chưa hỗ trợ. Giữ lại để gửi kèm khi chấm lại/lưu bữa (xem
  /// contract §4) — không tự tính lại ở client.
  final int? quality;

  const FoodAnalysisResult({
    required this.food,
    required this.description,
    this.imageKey,
    this.items = const [],
    this.flags = const [],
    this.comment,
    this.mealType,
    this.score,
    this.quality,
  });

  factory FoodAnalysisResult.fromJson(Map<String, dynamic> json) {
    final itemsJson = json['items'] as List<dynamic>? ?? const [];
    final flagsJson = json['flags'] as List<dynamic>? ?? const [];
    return FoodAnalysisResult(
      food: json['food'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      imageKey: json['imageKey'] as String?,
      items: itemsJson
          .map((e) => FoodAnalysisItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      flags: flagsJson
          .map((e) => MealFlag.fromApi(e as String?))
          .whereType<MealFlag>()
          .toList(),
      comment: json['comment'] as String?,
      mealType: json['mealType'] is String
          ? _mealTypeFromApiOrNull(json['mealType'] as String)
          : null,
      score: json['score'] != null
          ? MealScore.fromJson(json['score'] as Map<String, dynamic>)
          : null,
      quality: _qualityFromJson(json['quality']),
    );
  }
}

/// Kẹp về [0,15] — phòng backend cũ/lạ gửi giá trị ngoài khoảng; thiếu/không
/// phải số → null (xem contract §1).
int? _qualityFromJson(dynamic value) {
  final n = (value as num?)?.toInt();
  if (n == null) return null;
  return n.clamp(0, 15);
}

MealType? _mealTypeFromApiOrNull(String value) {
  for (final t in MealType.values) {
    if (t.apiValue == value) return t;
  }
  return null;
}

/// Một món ăn do AI nhận diện — cấu trúc trùng với [MealItemInput] nên có thể
/// convert 1-1 khi lưu bữa ăn.
class FoodAnalysisItem {
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const FoodAnalysisItem({
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory FoodAnalysisItem.fromJson(Map<String, dynamic> json) {
    return FoodAnalysisItem(
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
    );
  }
}

// ── MealFlag ──────────────────────────────────────────────────────────────────
// Tập giá trị cố định theo contract — giá trị lạ từ backend bị bỏ qua khi parse.

enum MealFlag {
  vegetables('VEGETABLES', 'Nhiều rau'),
  leanProtein('LEAN_PROTEIN', 'Đạm nạc'),
  wholeGrain('WHOLE_GRAIN', 'Ngũ cốc nguyên hạt'),
  fruit('FRUIT', 'Trái cây'),
  fried('FRIED', 'Chiên rán'),
  highSugar('HIGH_SUGAR', 'Nhiều đường'),
  sugaryDrink('SUGARY_DRINK', 'Đồ uống ngọt'),
  processedMeat('PROCESSED_MEAT', 'Thịt chế biến'),
  highSodium('HIGH_SODIUM', 'Nhiều muối');

  final String apiValue;
  final String label;
  const MealFlag(this.apiValue, this.label);

  /// true nếu đây là flag tích cực (dùng để chọn màu chip).
  bool get isPositive =>
      this == vegetables ||
      this == leanProtein ||
      this == wholeGrain ||
      this == fruit;

  static MealFlag? fromApi(String? value) {
    if (value == null) return null;
    for (final f in MealFlag.values) {
      if (f.apiValue == value) return f;
    }
    return null;
  }
}

// ── MealScore ─────────────────────────────────────────────────────────────────

/// Chữ xếp hạng bữa ăn — A tốt nhất, F kém nhất.
enum MealGrade {
  a('A'),
  b('B'),
  c('C'),
  d('D'),
  f('F');

  final String apiValue;
  const MealGrade(this.apiValue);

  static MealGrade fromApi(String? value) {
    for (final g in MealGrade.values) {
      if (g.apiValue == value) return g;
    }
    return MealGrade.c;
  }
}

class MealScoreBreakdownItem {
  final String key;
  final String label;
  final int points;
  final int max;

  const MealScoreBreakdownItem({
    required this.key,
    required this.label,
    required this.points,
    required this.max,
  });

  factory MealScoreBreakdownItem.fromJson(Map<String, dynamic> json) {
    return MealScoreBreakdownItem(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      points: (json['points'] as num?)?.toInt() ?? 0,
      max: (json['max'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Điểm chấm bữa ăn (0-100), deterministic phía backend — xem contract §1.2.
class MealScore {
  final int value;
  final MealGrade grade;
  final List<MealScoreBreakdownItem> breakdown;
  final List<String> highlights;
  final List<String> improvements;

  /// Mức calo gợi ý cho bữa này (= targets.calories × tỉ trọng loại bữa) —
  /// null nếu backend cũ chưa hỗ trợ. Dùng để hiện dòng "Đang chấm theo...".
  final int? mealBudgetCalories;

  /// Nguồn điểm QUALITY: "AI" (chấm bởi Gemini) hoặc "RULE" (suy từ flags) —
  /// null nếu backend cũ chưa hỗ trợ.
  final String? qualitySource;

  const MealScore({
    required this.value,
    required this.grade,
    this.breakdown = const [],
    this.highlights = const [],
    this.improvements = const [],
    this.mealBudgetCalories,
    this.qualitySource,
  });

  factory MealScore.fromJson(Map<String, dynamic> json) {
    final breakdownJson = json['breakdown'] as List<dynamic>? ?? const [];
    final highlightsJson = json['highlights'] as List<dynamic>? ?? const [];
    final improvementsJson = json['improvements'] as List<dynamic>? ?? const [];
    return MealScore(
      value: (json['value'] as num?)?.toInt() ?? 0,
      grade: MealGrade.fromApi(json['grade'] as String?),
      breakdown: breakdownJson
          .map((e) => MealScoreBreakdownItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      highlights: highlightsJson.map((e) => e.toString()).toList(),
      improvements: improvementsJson.map((e) => e.toString()).toList(),
      mealBudgetCalories: (json['mealBudgetCalories'] as num?)?.toInt(),
      qualitySource: json['qualitySource'] as String?,
    );
  }
}
