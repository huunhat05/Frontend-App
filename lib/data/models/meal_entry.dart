/// Loại bữa ăn — xác định màu label trong timeline và thứ tự hiển thị.
enum MealType { breakfast, lunch, dinner, snack }

/// Model bất biến cho một bữa ăn trong ngày, dùng cho timeline dinh dưỡng.
/// Visual constants (gradient, icon) không nằm ở đây — chúng được map trong
/// widget tương ứng để giữ model thuần Dart.
class MealEntry {
  /// Loại bữa (xác định màu sắc label tab trong timeline).
  final MealType type;

  /// Tên hiển thị: 'Bữa sáng', 'Bữa trưa', ...
  final String name;

  /// Giờ ghi nhận, vd '07:30'. null nếu bữa chưa có dữ liệu.
  final String? time;

  /// Tổng calo (kcal).
  final double calories;

  /// Chất béo (g).
  final double fatG;

  /// Tinh bột / carbohydrate (g).
  final double carbsG;

  /// Protein (g).
  final double proteinG;

  /// true = bữa đã có dữ liệu, false = slot trống (hiển thị 000 kcal).
  final bool isFilled;

  const MealEntry({
    required this.type,
    required this.name,
    this.time,
    required this.calories,
    required this.fatG,
    required this.carbsG,
    required this.proteinG,
    required this.isFilled,
  });

  @override
  String toString() =>
      'MealEntry($name, ${calories.toStringAsFixed(0)} kcal, filled=$isFilled)';
}
