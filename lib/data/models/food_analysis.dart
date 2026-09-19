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

  const FoodAnalysisResult({
    required this.food,
    required this.description,
    this.imageKey,
    this.items = const [],
  });

  factory FoodAnalysisResult.fromJson(Map<String, dynamic> json) {
    final itemsJson = json['items'] as List<dynamic>? ?? const [];
    return FoodAnalysisResult(
      food: json['food'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      imageKey: json['imageKey'] as String?,
      items: itemsJson
          .map((e) => FoodAnalysisItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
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
