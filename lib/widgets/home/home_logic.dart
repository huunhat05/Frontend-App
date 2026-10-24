import '../../data/models/daily_nutrition.dart';
import '../../data/models/home_summary.dart';
import '../../data/models/meal_entry.dart';
import '../../data/repositories/nutrition_repository.dart' show formatApiDate;
import 'home_style.dart' show fmtInt;

// Logic thuần (không widget) của trang chủ: lời chào theo ngữ cảnh, gợi ý bữa,
// dữ liệu tuần / cân nặng / chất lượng. Mọi hàm nhận "bây giờ" qua tham số.

const kMainMeals = [MealType.breakfast, MealType.lunch, MealType.dinner];

// ── Bữa tiếp theo + gợi ý ─────────────────────────────────────────────────────

/// Bữa nên ghi tiếp theo theo giờ hiện tại; null khi đã ghi đủ 3 bữa chính.
MealType? nextMeal(Set<MealType> logged, int hour) {
  // Khung giờ khớp với backend (MealType.inferFromTime).
  final byTime = hour >= 5 && hour < 10
      ? MealType.breakfast
      : hour >= 10 && hour < 14
          ? MealType.lunch
          : hour >= 17 && hour < 22
              ? MealType.dinner
              : MealType.snack;
  if (!logged.contains(byTime)) return byTime;
  final from = kMainMeals.indexOf(byTime);
  for (var i = from < 0 ? 0 : from + 1; i < kMainMeals.length; i++) {
    if (!logged.contains(kMainMeals[i])) return kMainMeals[i];
  }
  return kMainMeals.every(logged.contains)
      ? null
      : kMainMeals.firstWhere((m) => !logged.contains(m));
}

enum MacroKey { protein, carbs, fat }

/// Macro đang hụt xa mục tiêu nhất — chỉ trả về khi thật sự thiếu (<85%).
MacroKey? mostBehindMacro(HomeToday today) {
  final t = today.targets;
  if (t == null) return null;
  final ratios = [
    (MacroKey.protein, t.proteinG > 0 ? today.totals.proteinG / t.proteinG : 1.0),
    (MacroKey.carbs, t.carbsG > 0 ? today.totals.carbsG / t.carbsG : 1.0),
    (MacroKey.fat, t.fatG > 0 ? today.totals.fatG / t.fatG : 1.0),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return ratios.first.$2 < 0.85 ? ratios.first.$1 : null;
}

int _round50(double n) => (n / 50).round() * 50;

/// Câu hướng dẫn cho bữa tiếp theo — KHÔNG lặp lại tổng calo đã có ở vòng.
String mealGuidance(HomeToday today, MealType? meal) {
  if (meal == null) return 'Tuyệt vời! Còn ăn thêm gì thì ghi vào bữa phụ nhé.';
  final t = today.targets;
  if (t == null) return 'Chụp món để Snaf tính calo và dinh dưỡng giúp bạn.';
  final remaining = t.calories - today.totals.calories;
  if (remaining <= 0) return 'Đã đủ calo hôm nay, nếu đói hãy chọn món nhẹ.';

  final unloggedMains =
      kMainMeals.where((m) => !today.loggedMealTypes.contains(m)).length;
  // Bữa chính: chia đều phần còn lại cho các bữa chính chưa ghi.
  // Bữa phụ: phần nhỏ, tối đa 300 kcal.
  final double share = meal == MealType.snack
      ? (remaining * (unloggedMains > 0 ? 0.25 : 0.5)).clamp(0, 300).toDouble()
      : remaining / (unloggedMains < 1 ? 1 : unloggedMains);
  final hint =
      mostBehindMacro(today) == MacroKey.protein ? ', ưu tiên món giàu đạm' : '';
  if (share < 100) return 'Gợi ý dưới 100 kcal, chọn món nhẹ$hint.';
  final lo = _round50(share * 0.85);
  final hiRaw = _round50(share * 1.15);
  final hi = hiRaw > lo + 50 ? hiRaw : lo + 50;
  return 'Gợi ý khoảng ${fmtInt(lo)}–${fmtInt(hi)} kcal$hint.';
}

// ── Lời chào theo ngữ cảnh ────────────────────────────────────────────────────

/// Một câu phụ dưới lời chào, ưu tiên từ trên xuống dưới.
String contextualGreeting(int hour, HomeToday today, HomeStreak streak) {
  final logged = today.loggedMealTypes;
  final target = today.targets?.calories ?? 0;
  final eaten = today.totals.calories;
  final nothingLogged = !streak.loggedToday && logged.isEmpty;

  // 1. Theo calo so với mục tiêu.
  if (target > 0) {
    if (eaten > target * 1.1) {
      return 'Hôm nay hơi vượt calo, các bữa sau chọn món nhẹ nhé';
    }
    if (eaten >= target * 0.95) {
      return hour >= 17
          ? 'Hôm nay đủ calo rồi, tối nay ăn nhẹ thôi'
          : 'Bạn đã đạt mục tiêu calo hôm nay, làm tốt lắm!';
    }
  }
  // 2. Chuỗi sắp đứt: tối rồi mà chưa ghi gì.
  if (nothingLogged && streak.current > 0 && hour >= 18) {
    return 'Ghi 1 bữa để giữ chuỗi ${streak.current} ngày';
  }
  // 3. Đến giờ một bữa chính mà chưa ghi.
  if (hour >= 5 && hour < 10 && !logged.contains(MealType.breakfast)) {
    return 'Chào ngày mới, chụp bữa sáng nhé';
  }
  if (hour >= 11 && hour < 14 && !logged.contains(MealType.lunch)) {
    return 'Sắp trưa rồi, chụp bữa trưa nhé';
  }
  if (hour >= 17 && hour < 21 && !logged.contains(MealType.dinner)) {
    return 'Đến giờ ăn tối rồi, chụp bữa tối nhé';
  }
  // 4. Chưa ghi gì hôm nay.
  if (nothingLogged) {
    return streak.current > 0
        ? 'Ghi 1 bữa để giữ chuỗi ${streak.current} ngày'
        : 'Ghi bữa đầu tiên để bắt đầu chuỗi ngày nhé';
  }
  // 5. Mặc định: khích lệ.
  return streak.current > 1
      ? 'Chuỗi ${streak.current} ngày rồi, cứ thế phát huy nhé!'
      : 'Bạn đang đi đúng hướng, cứ thế phát huy nhé!';
}

// ── Dữ liệu theo ngày từ /nutrition/month ─────────────────────────────────────

typedef DayMap = Map<String, MonthDaySummary>;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

const _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const _weekdayLong = [
  'thứ Hai',
  'thứ Ba',
  'thứ Tư',
  'thứ Năm',
  'thứ Sáu',
  'thứ Bảy',
  'Chủ nhật',
];

class WeekDot {
  final String label;
  final String longLabel;
  final bool lit;
  final bool isToday;
  final bool isFuture;

  const WeekDot({
    required this.label,
    required this.longLabel,
    required this.lit,
    required this.isToday,
    required this.isFuture,
  });
}

/// 7 ngày Thứ Hai → Chủ nhật của tuần chứa [now]. Hôm nay sáng nếu đã ghi bữa.
List<WeekDot> weekDots(DateTime now, DayMap days, bool loggedToday) {
  final today = _day(now);
  final mondayOffset = today.weekday - 1; // T2 = 0 … CN = 6
  final monday = _addDays(today, -mondayOffset);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final isToday = i == mondayOffset;
        final day = days[formatApiDate(_addDays(monday, i))];
        return WeekDot(
          label: _weekdayShort[i],
          longLabel: _weekdayLong[i],
          isToday: isToday,
          isFuture: i > mondayOffset,
          lit: (day != null && day.hasData) || (isToday && loggedToday),
        );
      }(),
  ];
}

/// Câu mô tả cho trình đọc màn hình.
String weekSummaryText(List<WeekDot> dots) {
  final n = dots.where((d) => d.lit).length;
  final parts = dots.map((d) =>
      '${d.longLabel}${d.isToday ? ' (hôm nay)' : ''}: '
      '${d.lit ? 'đã ghi' : d.isFuture ? 'chưa tới' : 'chưa ghi'}');
  return 'Tuần này đã ghi $n trên 7 ngày. ${parts.join(', ')}.';
}

// ── Tổng kết tuần ─────────────────────────────────────────────────────────────

class WeeklySummary {
  final int loggedDays;
  final double avgKcal;
  final double? targetKcal;

  /// % thay đổi protein TB so với 7 ngày trước đó; null khi không đủ dữ liệu.
  final int? proteinChangePct;

  const WeeklySummary({
    required this.loggedDays,
    required this.avgKcal,
    required this.targetKcal,
    required this.proteinChangePct,
  });
}

/// Chỉ hiện vào Chủ nhật & Thứ Hai (giờ máy).
bool isWeeklySummaryDay(DateTime now) =>
    now.weekday == DateTime.sunday || now.weekday == DateTime.monday;

({int n, double avgKcal, double avgProtein}) _windowStats(
    DateTime now, DayMap days, int from, int to) {
  var n = 0;
  var kcal = 0.0;
  var protein = 0.0;
  for (var k = from; k <= to; k++) {
    final d = days[formatApiDate(_addDays(now, -k))];
    final totals = d?.totals;
    if (d == null || !d.hasData || totals == null) continue;
    n++;
    kcal += totals.calories;
    protein += totals.proteinG;
  }
  return (
    n: n,
    avgKcal: n > 0 ? kcal / n : 0,
    avgProtein: n > 0 ? protein / n : 0,
  );
}

/// 7 ngày vừa xong (không tính hôm nay vì còn dở) so với 7 ngày liền trước.
/// Ít hơn 3 ngày có dữ liệu → null (ẩn thẻ).
WeeklySummary? weeklySummary(DateTime now, DayMap days, double? targetKcal) {
  final cur = _windowStats(now, days, 1, 7);
  if (cur.n < 3) return null;
  final prev = _windowStats(now, days, 8, 14);
  int? pct;
  if (prev.n >= 2 && prev.avgProtein > 0) {
    pct = ((cur.avgProtein - prev.avgProtein) / prev.avgProtein * 100).round();
  }
  return WeeklySummary(
    loggedDays: cur.n,
    avgKcal: cur.avgKcal,
    targetKcal: targetKcal,
    proteinChangePct: pct,
  );
}

// ── Cân nặng 30 ngày ──────────────────────────────────────────────────────────

class WeightPoint {
  /// Số ngày tính từ đầu cửa sổ 30 ngày (0..29).
  final int x;
  final double kg;
  const WeightPoint(this.x, this.kg);
}

/// Các lần cân trong 30 ngày gần nhất (cũ → mới). [todayKg] (từ /nutrition
/// hôm nay) ghi đè điểm của hôm nay.
List<WeightPoint> weightSeries(DateTime now, DayMap days, double? todayKg) {
  final out = <WeightPoint>[];
  for (var k = 29; k >= 0; k--) {
    var kg = days[formatApiDate(_addDays(now, -k))]?.weightKg;
    if (k == 0 && todayKg != null) kg = todayKg;
    if (kg != null) out.add(WeightPoint(29 - k, kg));
  }
  return out;
}

/// Số thập phân kiểu Việt: 72,4.
String fmtKg(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// "−0,8 kg" / "+1,2 kg" / "Không đổi".
String fmtWeightChange(double delta) {
  final r = (delta * 10).round() / 10;
  if (r == 0) return 'Không đổi';
  return '${r < 0 ? '−' : '+'}${fmtKg(r.abs())} kg';
}

// ── Chất lượng ăn uống hôm nay ────────────────────────────────────────────────

enum DayGrade { a, b, c, d, f }

/// Cùng ngưỡng với MealScoreCalculator ở backend.
DayGrade gradeOf(int v) => v >= 85
    ? DayGrade.a
    : v >= 70
        ? DayGrade.b
        : v >= 55
            ? DayGrade.c
            : v >= 40
                ? DayGrade.d
                : DayGrade.f;

const kGradeLetter = {
  DayGrade.a: 'A',
  DayGrade.b: 'B',
  DayGrade.c: 'C',
  DayGrade.d: 'D',
  DayGrade.f: 'F',
};

const kGradeLabel = {
  DayGrade.a: 'Rất cân đối',
  DayGrade.b: 'Khá cân đối',
  DayGrade.c: 'Tạm ổn',
  DayGrade.d: 'Cần cải thiện',
  DayGrade.f: 'Chưa cân đối',
};

class DayQuality {
  final int value;
  final DayGrade grade;
  final int scoredMeals;

  /// Một gợi ý cải thiện (từ bữa điểm thấp nhất); không có thì là một điểm tốt.
  final String? tip;
  final bool tipIsPositive;

  const DayQuality({
    required this.value,
    required this.grade,
    required this.scoredMeals,
    required this.tip,
    required this.tipIsPositive,
  });
}

/// Điểm cả ngày = trung bình điểm các bữa đã chấm, trọng số theo calo
/// (bữa lớn ảnh hưởng nhiều hơn).
DayQuality? dayQuality(List<MealEntry>? meals) {
  final scored =
      (meals ?? const <MealEntry>[]).where((m) => m.isFilled && m.score != null).toList();
  if (scored.isEmpty) return null;
  double w(MealEntry m) => m.calories < 0 ? 0 : m.calories;
  final weight = scored.fold(0.0, (s, m) => s + w(m));
  final value = (weight > 0
          ? scored.fold(0.0, (s, m) => s + m.score!.value * w(m)) / weight
          : scored.fold(0.0, (s, m) => s + m.score!.value) / scored.length)
      .round();
  final worst = ([...scored]..sort((a, b) => a.score!.value.compareTo(b.score!.value))).first;
  final best = ([...scored]..sort((a, b) => b.score!.value.compareTo(a.score!.value))).first;
  String? firstNonBlank(List<String> xs) {
    for (final t in xs) {
      if (t.trim().isNotEmpty) return t;
    }
    return null;
  }

  final improvement = firstNonBlank(worst.score!.improvements);
  final highlight = firstNonBlank(best.score!.highlights);
  return DayQuality(
    value: value,
    grade: gradeOf(value),
    scoredMeals: scored.length,
    tip: improvement ?? highlight,
    tipIsPositive: improvement == null && highlight != null,
  );
}
