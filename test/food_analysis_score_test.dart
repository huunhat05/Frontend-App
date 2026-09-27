import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/food_analysis.dart';
import 'package:snaf/data/models/meal_entry.dart';

void main() {
  group('MealScore.fromJson', () {
    test('parses full contract shape', () {
      final json = {
        'value': 78,
        'grade': 'B',
        'breakdown': [
          {'key': 'CALORIES', 'label': 'Năng lượng', 'points': 32, 'max': 40},
          {'key': 'MACRO_BALANCE', 'label': 'Cân bằng macro', 'points': 28, 'max': 30},
          {'key': 'PROTEIN', 'label': 'Đạm', 'points': 10, 'max': 15},
          {'key': 'QUALITY', 'label': 'Chất lượng', 'points': 8, 'max': 15},
        ],
        'highlights': ['Đủ đạm cho bữa trưa'],
        'improvements': ['Hơi nhiều chất béo — thử món luộc/hấp'],
      };

      final score = MealScore.fromJson(json);

      expect(score.value, 78);
      expect(score.grade, MealGrade.b);
      expect(score.breakdown, hasLength(4));
      expect(score.breakdown[0].key, 'CALORIES');
      expect(score.breakdown[0].points, 32);
      expect(score.breakdown[0].max, 40);
      expect(score.highlights, ['Đủ đạm cho bữa trưa']);
      expect(score.improvements, ['Hơi nhiều chất béo — thử món luộc/hấp']);
    });

    test('tolerates missing optional fields', () {
      final score = MealScore.fromJson(const {'value': 55, 'grade': 'C'});
      expect(score.value, 55);
      expect(score.grade, MealGrade.c);
      expect(score.breakdown, isEmpty);
      expect(score.highlights, isEmpty);
      expect(score.improvements, isEmpty);
    });

    test('unknown grade falls back to C', () {
      final score = MealScore.fromJson(const {'value': 10, 'grade': 'Z'});
      expect(score.grade, MealGrade.c);
    });
  });

  group('MealFlag.fromApi', () {
    test('parses known values and drops unknown ones', () {
      expect(MealFlag.fromApi('VEGETABLES'), MealFlag.vegetables);
      expect(MealFlag.fromApi('FRIED'), MealFlag.fried);
      expect(MealFlag.fromApi('NOT_A_REAL_FLAG'), isNull);
      expect(MealFlag.fromApi(null), isNull);
    });

    test('isPositive matches contract split', () {
      expect(MealFlag.vegetables.isPositive, isTrue);
      expect(MealFlag.leanProtein.isPositive, isTrue);
      expect(MealFlag.wholeGrain.isPositive, isTrue);
      expect(MealFlag.fruit.isPositive, isTrue);
      expect(MealFlag.fried.isPositive, isFalse);
      expect(MealFlag.highSugar.isPositive, isFalse);
      expect(MealFlag.sugaryDrink.isPositive, isFalse);
      expect(MealFlag.processedMeat.isPositive, isFalse);
      expect(MealFlag.highSodium.isPositive, isFalse);
    });
  });

  group('FoodAnalysisResult.fromJson — new AI-score fields', () {
    test('parses flags/comment/mealType/score together', () {
      final json = {
        'food': true,
        'description': 'Phở bò',
        'items': <dynamic>[],
        'imageKey': 'key-123',
        'flags': ['VEGETABLES', 'FRIED', 'BOGUS'],
        'comment': 'Phở thơm ngon, thêm ít rau sống nữa là tròn vị!',
        'mealType': 'LUNCH',
        'score': {'value': 78, 'grade': 'B'},
      };

      final result = FoodAnalysisResult.fromJson(json);

      expect(result.flags, [MealFlag.vegetables, MealFlag.fried]);
      expect(result.comment, 'Phở thơm ngon, thêm ít rau sống nữa là tròn vị!');
      expect(result.mealType, MealType.lunch);
      expect(result.score, isNotNull);
      expect(result.score!.value, 78);
    });

    test('is null-safe / tolerant when talking to an older backend', () {
      final json = {
        'food': true,
        'description': 'Phở bò',
        'items': <dynamic>[],
      };

      final result = FoodAnalysisResult.fromJson(json);

      expect(result.flags, isEmpty);
      expect(result.comment, isNull);
      expect(result.mealType, isNull);
      expect(result.score, isNull);
    });

    test('score is explicitly null when JSON has score: null', () {
      final json = {
        'food': false,
        'description': 'Không phải đồ ăn',
        'score': null,
      };
      final result = FoodAnalysisResult.fromJson(json);
      expect(result.score, isNull);
      expect(result.food, isFalse);
    });
  });
}
