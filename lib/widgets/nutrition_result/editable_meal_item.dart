

import '../../data/models/food_analysis.dart';
import '../../data/models/meal_entry.dart';

/// Món đang chỉnh sửa cục bộ trước khi lưu.
class EditableMealItem {
  final String id; // key cục bộ, chỉ dùng cho ListView
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const EditableMealItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory EditableMealItem.fromAnalysis(FoodAnalysisItem item, int index) {
    return EditableMealItem(
      id: 'ai_$index',
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
      calories: item.calories,
      proteinG: item.proteinG,
      fatG: item.fatG,
      carbsG: item.carbsG,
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
