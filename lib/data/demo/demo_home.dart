import '../models/daily_nutrition.dart';
import '../models/health_profile.dart';
import '../models/home_summary.dart';
import '../models/meal_entry.dart';

// ── Trang chủ cho tài khoản demo ──────────────────────────────────────────────
// Bản rút gọn của HomeServiceImpl (backend): cùng nhiệm vụ, điểm, ngưỡng và
// huy hiệu để màn Home demo hiển thị giống thật. Sửa quy tắc ở backend thì
// sửa cả ở đây.

/// Tổng 1 ngày của tài khoản demo.
class DemoDay {
  final DailyNutrition totals;
  final Set<MealType> mealTypes;

  const DemoDay({required this.totals, required this.mealTypes});

  int get mainMeals =>
      mealTypes.where((t) => t != MealType.snack).length;
}

bool _calOk(DemoDay? d, NutritionTargets? t) {
  if (d == null || t == null || t.calories <= 0) return false;
  final r = d.totals.calories / t.calories;
  return r >= 0.85 && r <= 1.10;
}

bool _proteinOk(DemoDay? d, NutritionTargets? t) {
  if (d == null || t == null || t.proteinG <= 0) return false;
  return d.totals.proteinG / t.proteinG >= 0.90;
}

int _pointsOf(DemoDay? d, bool weight, NutritionTargets? t) {
  var p = weight ? 10 : 0;
  if (d == null || d.mealTypes.isEmpty) return p;
  p += 10;
  if (d.mainMeals >= 3) p += 30;
  if (_calOk(d, t)) p += 30;
  if (_proteinOk(d, t)) p += 20;
  return p;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _minus(DateTime d, int n) => DateTime(d.year, d.month, d.day - n);

HomeSummary buildDemoHomeSummary({
  required DateTime today,
  required Map<DateTime, DemoDay> days,
  required Set<DateTime> weightDates,
  required NutritionTargets? targets,
}) {
  today = _day(today);
  final logged = {
    for (final e in days.entries)
      if (!e.key.isAfter(today) && e.value.mealTypes.isNotEmpty) e.key: e.value,
  };
  final weights = weightDates.where((d) => !d.isAfter(today)).toSet();
  final todayData = logged[today];
  final weightToday = weights.contains(today);

  var total = 0, targetDays = 0, totalMeals = 0;
  for (final date in {...logged.keys, ...weights}) {
    final d = logged[date];
    total += _pointsOf(d, weights.contains(date), targets);
    if (d != null) {
      totalMeals += d.mealTypes.length;
      if (_calOk(d, targets)) targetDays++;
    }
  }

  // Chuỗi hiện tại (hôm nay chưa ghi thì tính tới hôm qua) + kỷ lục.
  var cursor = logged.containsKey(today) ? today : _minus(today, 1);
  var current = 0;
  while (logged.containsKey(cursor)) {
    current++;
    cursor = _minus(cursor, 1);
  }
  var best = current, run = 0;
  DateTime? prev;
  for (final date in logged.keys.toList()..sort()) {
    run = (prev != null && _minus(date, 1) == prev) ? run + 1 : 1;
    if (run > best) best = run;
    prev = date;
  }

  final mealCount = todayData?.mealTypes.length ?? 0;
  final mainMeals = todayData?.mainMeals ?? 0;
  final cal = todayData?.totals.calories ?? 0;
  final protein = todayData?.totals.proteinG ?? 0;
  final missions = [
    HomeMission(
      code: 'FIRST_MEAL',
      title: 'Ghi bữa đầu tiên',
      description: 'Ghi ít nhất một bữa ăn trong hôm nay.',
      points: 10,
      progress: mealCount >= 1 ? 1 : 0,
      target: 1,
      unit: 'bữa',
      completed: mealCount >= 1,
    ),
    HomeMission(
      code: 'THREE_MEALS',
      title: 'Ghi đủ 3 bữa chính',
      description: 'Ghi đủ bữa sáng, trưa và tối.',
      points: 30,
      progress: mainMeals.toDouble(),
      target: 3,
      unit: 'bữa',
      completed: mainMeals >= 3,
    ),
    if (targets != null && targets.calories > 0)
      HomeMission(
        code: 'CALORIES',
        title: 'Đạt mục tiêu calo',
        description: 'Tổng calo trong khoảng 85%–110% mục tiêu.',
        points: 30,
        progress: cal.roundToDouble(),
        target: targets.calories,
        unit: 'kcal',
        completed: _calOk(todayData, targets),
      ),
    if (targets != null && targets.proteinG > 0)
      HomeMission(
        code: 'PROTEIN',
        title: 'Đủ protein',
        description: 'Ăn đủ ít nhất 90% lượng protein mục tiêu.',
        points: 20,
        progress: protein.roundToDouble(),
        target: targets.proteinG,
        unit: 'g',
        completed: _proteinOk(todayData, targets),
      ),
    HomeMission(
      code: 'WEIGHT',
      title: 'Cập nhật cân nặng',
      description: 'Ghi cân nặng của bạn hôm nay.',
      points: 10,
      progress: weightToday ? 1 : 0,
      target: 1,
      unit: 'lần',
      completed: weightToday,
    ),
  ];

  HomeAchievement ach(String code, String title, String desc, int p, int t) =>
      HomeAchievement(
        code: code,
        title: title,
        description: desc,
        progress: p > t ? t : p,
        target: t,
        unlocked: p >= t,
      );

  return HomeSummary(
    date: today,
    today: HomeToday(
      totals: todayData?.totals ??
          const DailyNutrition(calories: 0, fatG: 0, carbsG: 0, proteinG: 0),
      targets: targets,
      loggedMealTypes: todayData?.mealTypes ?? const {},
      weightLogged: weightToday,
    ),
    streak: HomeStreak(
      current: current,
      best: best,
      loggedToday: logged.containsKey(today),
    ),
    points: HomePoints(
      total: total,
      today: missions.where((m) => m.completed).fold(0, (s, m) => s + m.points),
      todayMax: missions.fold(0, (s, m) => s + m.points),
    ),
    missions: missions,
    achievements: [
      ach('FIRST_LOG', 'Khởi đầu', 'Ghi bữa ăn đầu tiên.', logged.length, 1),
      ach('STREAK_3', 'Giữ nhịp', 'Ghi liên tục 3 ngày.', best, 3),
      ach('STREAK_7', 'Một tuần bền bỉ', 'Ghi liên tục 7 ngày.', best, 7),
      ach('STREAK_30', 'Kỷ luật thép', 'Ghi liên tục 30 ngày.', best, 30),
      ach('MEALS_30', '30 bữa ăn', 'Ghi tổng cộng 30 bữa.', totalMeals, 30),
      ach('MEALS_100', '100 bữa ăn', 'Ghi tổng cộng 100 bữa.', totalMeals, 100),
      ach('TARGET_7', 'Đúng mục tiêu', '7 ngày đạt mục tiêu calo.', targetDays, 7),
      ach('WEIGHT_5', 'Theo dõi cân nặng', 'Ghi cân nặng 5 lần.', weights.length, 5),
      ach('POINTS_1000', 'Nghìn điểm', 'Tích lũy 1.000 điểm.', total, 1000),
    ],
    insight: current >= 3
        ? HomeInsight(
            tone: InsightTone.positive,
            message: 'Bạn đã ghi liên tục $current ngày. Giữ vững nhịp này nhé!',
            coachPrompt: 'Nhận xét giúp mình chế độ ăn tuần này.',
          )
        : const HomeInsight(
            tone: InsightTone.info,
            message: 'Hôm qua bạn ăn hơi thiếu protein. '
                'Thử thêm trứng, ức gà hoặc đậu phụ vào bữa hôm nay.',
            coachPrompt: 'Mình hay thiếu protein, nên bổ sung món gì?',
          ),
  );
}
