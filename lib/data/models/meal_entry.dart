import 'food_analysis.dart';

/// Loại bữa ăn — xác định màu label trong timeline và thứ tự hiển thị.
/// Thứ tự cố định theo contract: BREAKFAST, LUNCH, DINNER, SNACK.
enum MealType {
  breakfast('BREAKFAST'),
  lunch('LUNCH'),
  dinner('DINNER'),
  snack('SNACK');

  final String apiValue;
  const MealType(this.apiValue);

  static MealType fromApi(String value) {
    for (final t in MealType.values) {
      if (t.apiValue == value) return t;
    }
    throw ArgumentError('MealType không hợp lệ: $value');
  }
}

/// Một món ăn trong một bữa (MealItemResponse).
class MealItem {
  final String id;
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const MealItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory MealItem.fromJson(Map<String, dynamic> json) {
    return MealItem(
      id: json['id'] as String? ?? '',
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

/// Input dùng để tạo/sửa một món ăn (POST /meals items[], PUT .../items/{id}).
class MealItemInput {
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const MealItemInput({
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'calories': calories,
      'proteinG': proteinG,
      'fatG': fatG,
      'carbsG': carbsG,
    };
  }
}

/// Món hay ăn (GET /meals/frequent): món đã ghi từ 2 lần trở lên, khẩu phần
/// và dinh dưỡng lấy theo lần ghi gần nhất. Dùng cho thẻ "Ghi nhanh" ở Home.
class FrequentFood {
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;
  final int count;

  const FrequentFood({
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
    required this.count,
  });

  factory FrequentFood.fromJson(Map<String, dynamic> json) {
    return FrequentFood(
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }

  MealItemInput toInput() => MealItemInput(
        name: name,
        quantity: quantity,
        unit: unit,
        calories: calories,
        proteinG: proteinG,
        fatG: fatG,
        carbsG: carbsG,
      );
}

/// Model bất biến cho một bữa ăn trong ngày, dùng cho timeline dinh dưỡng.
/// Visual constants (gradient, icon) không nằm ở đây — chúng được map trong
/// widget tương ứng để giữ model thuần Dart.
class MealEntry {
  /// Id bữa ăn ở backend — null nếu slot trống (chưa có món nào).
  final String? id;

  /// Loại bữa (xác định màu sắc label tab trong timeline).
  final MealType type;

  /// Tên hiển thị: 'Bữa sáng', 'Bữa trưa', ...
  final String name;

  /// Giờ ghi nhận, vd '07:30'. null nếu bữa chưa có dữ liệu.
  final String? time;

  /// Tổng calo (kcal) — tổng các món trong bữa.
  final double calories;

  /// Chất béo (g).
  final double fatG;

  /// Tinh bột / carbohydrate (g).
  final double carbsG;

  /// Protein (g).
  final double proteinG;

  /// true = bữa đã có dữ liệu, false = slot trống (hiển thị 000 kcal).
  final bool isFilled;

  /// Danh sách món ăn trong bữa — rỗng nếu slot trống.
  final List<MealItem> items;

  /// Link ảnh bữa ăn (URL ký tạm từ R2, hết hạn sau ~60 phút) — null nếu không có ảnh.
  final String? imageUrl;

  /// Điểm bữa ăn backend tính lúc đọc — null nếu slot trống hoặc hồ sơ chưa đủ targets.
  final MealScore? score;

  const MealEntry({
    this.id,
    required this.type,
    required this.name,
    this.time,
    required this.calories,
    required this.fatG,
    required this.carbsG,
    required this.proteinG,
    required this.isFilled,
    this.items = const [],
    this.imageUrl,
    this.score,
  });

  static const _nameByType = {
    MealType.breakfast: 'Bữa sáng',
    MealType.lunch: 'Bữa trưa',
    MealType.dinner: 'Bữa tối',
    MealType.snack: 'Bữa phụ',
  };

  factory MealEntry.fromJson(Map<String, dynamic> json) {
    final type = MealType.fromApi(json['mealType'] as String);
    final totals = json['totals'] as Map<String, dynamic>?;
    final itemsJson = json['items'] as List<dynamic>? ?? const [];
    final items = itemsJson
        .map((e) => MealItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return MealEntry(
      id: json['id'] as String?,
      type: type,
      name: _nameByType[type]!,
      time: json['eatenTime'] as String?,
      calories: (totals?['calories'] as num?)?.toDouble() ?? 0,
      fatG: (totals?['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (totals?['carbsG'] as num?)?.toDouble() ?? 0,
      proteinG: (totals?['proteinG'] as num?)?.toDouble() ?? 0,
      isFilled: items.isNotEmpty,
      items: items,
      imageUrl: json['imageUrl'] as String?,
      score: json['score'] is Map<String, dynamic>
          ? MealScore.fromJson(json['score'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  String toString() =>
      'MealEntry($name, ${calories.toStringAsFixed(0)} kcal, filled=$isFilled)';
}
