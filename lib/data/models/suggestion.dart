import 'meal_entry.dart';

/// Kết quả GET /nutrition/suggestions — gợi ý món còn thiếu cho một bữa.
class SuggestionsResult {
  final String date; // yyyy-MM-dd
  final MealType? mealType;

  /// targets − totals của bữa, kẹp ≥ 0 — cùng shape MacroTotals.
  final SuggestionRemaining remaining;

  final String summary;
  final List<NutritionSuggestion> suggestions;

  /// Lượt gợi ý AI còn lại hôm nay.
  final int remainingToday;

  final bool cached;

  /// Các bữa đã có món trong ngày — đánh dấu chip bữa đã ghi.
  final Set<MealType> loggedMealTypes;

  const SuggestionsResult({
    required this.date,
    this.mealType,
    required this.remaining,
    required this.summary,
    this.suggestions = const [],
    required this.remainingToday,
    this.cached = false,
    this.loggedMealTypes = const {},
  });

  factory SuggestionsResult.fromJson(Map<String, dynamic> json) {
    final suggestionsJson = json['suggestions'] as List<dynamic>? ?? const [];
    return SuggestionsResult(
      date: json['date'] as String? ?? '',
      mealType: json['mealType'] is String
          ? _mealTypeOrNull(json['mealType'] as String)
          : null,
      remaining: json['remaining'] != null
          ? SuggestionRemaining.fromJson(
              json['remaining'] as Map<String, dynamic>)
          : const SuggestionRemaining(
              calories: 0, proteinG: 0, fatG: 0, carbsG: 0),
      summary: json['summary'] as String? ?? '',
      suggestions: suggestionsJson
          .map((e) => NutritionSuggestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      remainingToday: (json['remainingToday'] as num?)?.toInt() ?? 0,
      cached: json['cached'] as bool? ?? false,
      loggedMealTypes: {
        for (final t in json['loggedMealTypes'] as List<dynamic>? ?? const [])
          if (t is String && _mealTypeOrNull(t) != null) _mealTypeOrNull(t)!,
      },
    );
  }
}

MealType? _mealTypeOrNull(String value) {
  for (final t in MealType.values) {
    if (t.apiValue == value) return t;
  }
  return null;
}

class SuggestionRemaining {
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const SuggestionRemaining({
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory SuggestionRemaining.fromJson(Map<String, dynamic> json) {
    return SuggestionRemaining(
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Một món gợi ý — shape tương thích [MealItemInput], có thể convert trực
/// tiếp để "Thêm vào nhật ký".
class NutritionSuggestion {
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;
  final String reason;

  const NutritionSuggestion({
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
    this.reason = '',
  });

  factory NutritionSuggestion.fromJson(Map<String, dynamic> json) {
    return NutritionSuggestion(
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
      reason: json['reason'] as String? ?? '',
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
