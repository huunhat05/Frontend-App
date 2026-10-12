import 'daily_nutrition.dart';
import 'health_profile.dart';
import 'meal_entry.dart';

// ── Trang chủ (GET /home) ──────────────────────────────────────────────────────
// Tóm tắt hôm nay + chuỗi ngày, điểm, nhiệm vụ hằng ngày, huy hiệu và nhận xét.
// Backend suy ra tất cả từ nhật ký bữa ăn + cân nặng (không lưu trạng thái riêng).

class HomeToday {
  final DailyNutrition totals;

  /// null nếu hồ sơ chưa hoàn thiện.
  final NutritionTargets? targets;

  /// Các bữa đã có món hôm nay.
  final Set<MealType> loggedMealTypes;
  final bool weightLogged;

  const HomeToday({
    required this.totals,
    required this.targets,
    required this.loggedMealTypes,
    required this.weightLogged,
  });

  factory HomeToday.fromJson(Map<String, dynamic> json) {
    final types = json['loggedMealTypes'] as List<dynamic>? ?? const [];
    return HomeToday(
      totals: DailyNutrition.fromJson(
        json['totals'] as Map<String, dynamic>? ?? const {},
      ),
      targets: json['targets'] != null
          ? NutritionTargets.fromJson(json['targets'] as Map<String, dynamic>)
          : null,
      loggedMealTypes: {for (final t in types) MealType.fromApi(t as String)},
      weightLogged: json['weightLogged'] as bool? ?? false,
    );
  }
}

class HomeStreak {
  /// Số ngày ghi liên tục (hôm nay chưa ghi thì tính tới hôm qua).
  final int current;
  final int best;
  final bool loggedToday;

  const HomeStreak({
    required this.current,
    required this.best,
    required this.loggedToday,
  });

  factory HomeStreak.fromJson(Map<String, dynamic> json) => HomeStreak(
        current: (json['current'] as num?)?.toInt() ?? 0,
        best: (json['best'] as num?)?.toInt() ?? 0,
        loggedToday: json['loggedToday'] as bool? ?? false,
      );
}

class HomePoints {
  final int total;
  final int today;
  final int todayMax;

  const HomePoints({
    required this.total,
    required this.today,
    required this.todayMax,
  });

  factory HomePoints.fromJson(Map<String, dynamic> json) => HomePoints(
        total: (json['total'] as num?)?.toInt() ?? 0,
        today: (json['today'] as num?)?.toInt() ?? 0,
        todayMax: (json['todayMax'] as num?)?.toInt() ?? 0,
      );
}

class HomeMission {
  final String code;
  final String title;
  final String description;
  final int points;
  final double progress;
  final double target;

  /// Đơn vị của progress/target: "bữa", "kcal", "g", "lần".
  final String unit;
  final bool completed;

  const HomeMission({
    required this.code,
    required this.title,
    required this.description,
    required this.points,
    required this.progress,
    required this.target,
    required this.unit,
    required this.completed,
  });

  factory HomeMission.fromJson(Map<String, dynamic> json) => HomeMission(
        code: json['code'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        points: (json['points'] as num?)?.toInt() ?? 0,
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        target: (json['target'] as num?)?.toDouble() ?? 0,
        unit: json['unit'] as String? ?? '',
        completed: json['completed'] as bool? ?? false,
      );
}

class HomeAchievement {
  final String code;
  final String title;
  final String description;
  final int progress;
  final int target;
  final bool unlocked;

  const HomeAchievement({
    required this.code,
    required this.title,
    required this.description,
    required this.progress,
    required this.target,
    required this.unlocked,
  });

  factory HomeAchievement.fromJson(Map<String, dynamic> json) =>
      HomeAchievement(
        code: json['code'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        progress: (json['progress'] as num?)?.toInt() ?? 0,
        target: (json['target'] as num?)?.toInt() ?? 0,
        unlocked: json['unlocked'] as bool? ?? false,
      );
}

enum InsightTone {
  positive,
  warning,
  info;

  static InsightTone fromApi(String? v) => switch (v) {
        'POSITIVE' => positive,
        'WARNING' => warning,
        _ => info,
      };
}

class HomeInsight {
  final InsightTone tone;
  final String message;

  /// Câu hỏi gợi ý để mở đầu cuộc trò chuyện với AI Coach.
  final String? coachPrompt;

  const HomeInsight({
    required this.tone,
    required this.message,
    this.coachPrompt,
  });

  factory HomeInsight.fromJson(Map<String, dynamic> json) => HomeInsight(
        tone: InsightTone.fromApi(json['tone'] as String?),
        message: json['message'] as String? ?? '',
        coachPrompt: json['coachPrompt'] as String?,
      );
}

class HomeSummary {
  final DateTime date;
  final HomeToday today;
  final HomeStreak streak;
  final HomePoints points;
  final List<HomeMission> missions;
  final List<HomeAchievement> achievements;
  final HomeInsight? insight;

  const HomeSummary({
    required this.date,
    required this.today,
    required this.streak,
    required this.points,
    required this.missions,
    required this.achievements,
    required this.insight,
  });

  factory HomeSummary.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parse) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => parse(e as Map<String, dynamic>))
            .toList();
    return HomeSummary(
      date: DateTime.parse(json['date'] as String),
      today: HomeToday.fromJson(
        json['today'] as Map<String, dynamic>? ?? const {},
      ),
      streak: HomeStreak.fromJson(
        json['streak'] as Map<String, dynamic>? ?? const {},
      ),
      points: HomePoints.fromJson(
        json['points'] as Map<String, dynamic>? ?? const {},
      ),
      missions: list('missions', HomeMission.fromJson),
      achievements: list('achievements', HomeAchievement.fromJson),
      insight: json['insight'] != null
          ? HomeInsight.fromJson(json['insight'] as Map<String, dynamic>)
          : null,
    );
  }
}
