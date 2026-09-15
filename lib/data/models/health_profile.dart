// ── Hồ sơ sức khỏe (B1) ─────────────────────────────────────────────────────────
// Model khớp 1-1 với `profile-meal-api-contract.md` — không tự đổi field/enum.

// ── Enums ─────────────────────────────────────────────────────────────────────

enum Gender {
  male('MALE', 'Nam'),
  female('FEMALE', 'Nữ'),
  other('OTHER', 'Khác');

  final String apiValue;
  final String label;
  const Gender(this.apiValue, this.label);

  static Gender? fromApi(String? value) {
    if (value == null) return null;
    for (final g in Gender.values) {
      if (g.apiValue == value) return g;
    }
    return null;
  }
}

enum ActivityLevel {
  sedentary('SEDENTARY', 'Ít vận động'),
  light('LIGHT', 'Vận động nhẹ'),
  moderate('MODERATE', 'Vừa phải'),
  active('ACTIVE', 'Năng động'),
  veryActive('VERY_ACTIVE', 'Rất năng động');

  final String apiValue;
  final String label;
  const ActivityLevel(this.apiValue, this.label);

  static ActivityLevel? fromApi(String? value) {
    if (value == null) return null;
    for (final a in ActivityLevel.values) {
      if (a.apiValue == value) return a;
    }
    return null;
  }
}

enum Goal {
  lose('LOSE', 'Giảm cân'),
  maintain('MAINTAIN', 'Giữ cân'),
  gain('GAIN', 'Tăng cân');

  final String apiValue;
  final String label;
  const Goal(this.apiValue, this.label);

  static Goal? fromApi(String? value) {
    if (value == null) return null;
    for (final g in Goal.values) {
      if (g.apiValue == value) return g;
    }
    return null;
  }
}

// ── NutritionTargets ─────────────────────────────────────────────────────────
// Cùng shape với MacroTotals (B2) — dùng chung cho ProfileResponse.targets và
// NutritionDayResponse.targets.

class NutritionTargets {
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const NutritionTargets({
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory NutritionTargets.fromJson(Map<String, dynamic> json) {
    return NutritionTargets(
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['proteinG'] as num?)?.toDouble() ?? 0,
      fatG: (json['fatG'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbsG'] as num?)?.toDouble() ?? 0,
    );
  }
}

// ── HealthProfile (ProfileResponse) ───────────────────────────────────────────

class HealthProfile {
  final String? fullName;
  final String email;
  final String? dob; // yyyy-MM-dd
  final int? age;
  final Gender? gender;
  final double? heightCm;
  final double? weightKg;
  final ActivityLevel? activityLevel;
  final Goal? goal;
  final double? targetWeightKg;
  final bool completed;
  final NutritionTargets? targets;

  const HealthProfile({
    required this.fullName,
    required this.email,
    required this.dob,
    required this.age,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goal,
    required this.targetWeightKg,
    required this.completed,
    required this.targets,
  });

  factory HealthProfile.fromJson(Map<String, dynamic> json) {
    return HealthProfile(
      fullName: json['fullName'] as String?,
      email: json['email'] as String? ?? '',
      dob: json['dob'] as String?,
      age: (json['age'] as num?)?.toInt(),
      gender: Gender.fromApi(json['gender'] as String?),
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      activityLevel: ActivityLevel.fromApi(json['activityLevel'] as String?),
      goal: Goal.fromApi(json['goal'] as String?),
      targetWeightKg: (json['targetWeightKg'] as num?)?.toDouble(),
      completed: json['completed'] as bool? ?? false,
      targets: json['targets'] != null
          ? NutritionTargets.fromJson(json['targets'] as Map<String, dynamic>)
          : null,
    );
  }
}

// ── ProfileUpdateInput (PUT /profile body) ───────────────────────────────────

class ProfileUpdateInput {
  final String? fullName;
  final String dob;
  final Gender gender;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activityLevel;
  final Goal goal;
  final double? targetWeightKg;

  const ProfileUpdateInput({
    this.fullName,
    required this.dob,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goal,
    this.targetWeightKg,
  });

  Map<String, dynamic> toJson() {
    return {
      if (fullName != null) 'fullName': fullName,
      'dob': dob,
      'gender': gender.apiValue,
      'heightCm': heightCm,
      'weightKg': weightKg,
      'activityLevel': activityLevel.apiValue,
      'goal': goal.apiValue,
      'targetWeightKg': targetWeightKg,
    };
  }
}

// ── WeightLogResponse (PUT /weights/{date}) ──────────────────────────────────

class WeightLogEntry {
  final String date; // yyyy-MM-dd
  final double weightKg;

  const WeightLogEntry({required this.date, required this.weightKg});

  factory WeightLogEntry.fromJson(Map<String, dynamic> json) {
    return WeightLogEntry(
      date: json['date'] as String? ?? '',
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 0,
    );
  }
}
