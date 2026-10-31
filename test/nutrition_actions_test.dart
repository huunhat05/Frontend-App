import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/data/models/food_analysis.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/data/repositories/nutrition_repository.dart';
import 'package:snaf/providers/nutrition_actions.dart';
import 'package:snaf/providers/nutrition_provider.dart';

class _FakeRepo implements NutritionRepository {
  final calls = <Map<String, Object?>>[];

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
    calls.add({
      'date': date,
      'mealType': mealType,
      'items': items.length,
      'source': source,
      'imageKey': imageKey,
      'flags': flags,
      'aiQuality': aiQuality,
      'idempotencyKey': idempotencyKey,
    });
    throw StateError('stop'); // Không cần MealEntry thật cho test này.
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('addMealItems chuyen nguyen tham so, ke ca idempotencyKey', () async {
    final repo = _FakeRepo();
    final c = ProviderContainer(
      overrides: [nutritionRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);

    final date = DateTime(2026, 10, 31);
    await expectLater(
      c.read(nutritionActionsProvider).addMealItems(
        date: date,
        mealType: MealType.lunch,
        items: const [
          MealItemInput(name: 'Cơm', calories: 200, proteinG: 4, fatG: 1, carbsG: 45),
        ],
        source: 'AI',
        imageKey: 'img_1',
        flags: const [MealFlag.vegetables],
        aiQuality: 80,
        idempotencyKey: 'key_1',
      ),
      throwsStateError,
    );

    expect(repo.calls.single, {
      'date': date,
      'mealType': MealType.lunch,
      'items': 1,
      'source': 'AI',
      'imageKey': 'img_1',
      'flags': [MealFlag.vegetables],
      'aiQuality': 80,
      'idempotencyKey': 'key_1',
    });
  });
}
