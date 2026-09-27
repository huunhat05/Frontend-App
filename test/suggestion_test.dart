import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/data/models/suggestion.dart';

void main() {
  group('SuggestionsResult.fromJson', () {
    test('parses full contract shape', () {
      final json = {
        'date': '2026-09-27',
        'mealType': 'DINNER',
        'remaining': {'calories': 620, 'proteinG': 40, 'fatG': 15, 'carbsG': 70},
        'summary': 'Bạn còn thiếu khoảng 40g đạm — ưu tiên món giàu protein, ít dầu mỡ.',
        'suggestions': [
          {
            'name': 'Cơm gà luộc',
            'quantity': 1,
            'unit': 'dĩa',
            'calories': 550,
            'proteinG': 38,
            'fatG': 12,
            'carbsG': 70,
            'reason': 'Nhiều đạm nạc, vừa đủ năng lượng còn lại',
          },
        ],
        'remainingToday': 18,
        'cached': true,
      };

      final result = SuggestionsResult.fromJson(json);

      expect(result.date, '2026-09-27');
      expect(result.mealType, MealType.dinner);
      expect(result.remaining.calories, 620);
      expect(result.remaining.proteinG, 40);
      expect(result.suggestions, hasLength(1));
      expect(result.suggestions.first.name, 'Cơm gà luộc');
      expect(result.suggestions.first.reason, 'Nhiều đạm nạc, vừa đủ năng lượng còn lại');
      expect(result.remainingToday, 18);
      expect(result.cached, isTrue);
    });

    test('handles empty suggestions (đã đủ calo)', () {
      final json = {
        'date': '2026-09-27',
        'mealType': 'SNACK',
        'remaining': {'calories': 50, 'proteinG': 0, 'fatG': 0, 'carbsG': 0},
        'summary': 'Bạn đã gần đủ năng lượng hôm nay…',
        'suggestions': <dynamic>[],
        'remainingToday': 20,
        'cached': false,
      };

      final result = SuggestionsResult.fromJson(json);
      expect(result.suggestions, isEmpty);
      expect(result.summary, contains('gần đủ'));
    });

    test('NutritionSuggestion.toInput() converts to MealItemInput 1:1', () {
      const s = NutritionSuggestion(
        name: 'Salad',
        quantity: 1,
        unit: 'dĩa',
        calories: 180,
        proteinG: 5,
        fatG: 9,
        carbsG: 18,
        reason: 'ít calo',
      );
      final input = s.toInput();
      expect(input.name, 'Salad');
      expect(input.calories, 180);
      expect(input.proteinG, 5);
      expect(input.fatG, 9);
      expect(input.carbsG, 18);
    });
  });
}
