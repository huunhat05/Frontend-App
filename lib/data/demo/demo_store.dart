import 'demo_home.dart';
import '../models/home_summary.dart';
import 'package:flutter/foundation.dart';

import '../models/api_response.dart';
import '../models/billing.dart';
import '../models/coach_message.dart';
import '../models/daily_nutrition.dart';
import '../models/entitlements.dart';
import '../models/food_analysis.dart';
import '../models/health_profile.dart';
import '../models/meal_entry.dart';
import '../models/suggestion.dart';
import '../repositories/nutrition_repository.dart' show formatApiDate;

// ── Tài khoản demo ─────────────────────────────────────────────────────────────
// Đăng nhập bằng email/mật khẩu dưới đây → vào app luôn, KHÔNG gọi backend.
// Dữ liệu giả nằm trong DemoStore (in-memory, do demoStoreProvider giữ): thêm/sửa/
// xoá món chạy được; đăng xuất hoặc reload trang thì về lại dữ liệu mẫu.
// Mặc định bật ở debug/profile, tắt ở release. Ép bật/tắt bằng:
//   flutter run --dart-define=SNAF_DEMO_LOGIN=true|false

const bool kDemoLoginEnabled =
    bool.fromEnvironment('SNAF_DEMO_LOGIN', defaultValue: !kReleaseMode);

const String kDemoEmail = 'khoi@gmail.com';
const String kDemoPassword = '12345';

bool isDemoCredentials(String email, String password) =>
    kDemoLoginEnabled &&
    email.trim().toLowerCase() == kDemoEmail &&
    password == kDemoPassword;

// ── Store dữ liệu giả ─────────────────────────────────────────────────────────
// Mô phỏng hành vi backend (xem contract): PUT /profile tính lại targets và ghi
// cân nặng hôm nay; PUT /weights/{date} của ngày mới nhất đồng bộ lại hồ sơ.

class DemoStore {
  DemoStore() {
    _seed();
  }

  static const _mealNames = {
    MealType.breakfast: 'Bữa sáng',
    MealType.lunch: 'Bữa trưa',
    MealType.dinner: 'Bữa tối',
    MealType.snack: 'Bữa phụ',
  };

  late HealthProfile profile;

  // date (yyyy-MM-dd) → mealType → bữa ăn
  final Map<String, Map<MealType, _DemoMeal>> _meals = {};
  // date (yyyy-MM-dd) → cân nặng
  final Map<String, double> _weights = {};
  int _nextId = 1;

  String _id(String prefix) => 'demo-$prefix-${_nextId++}';

  String get _todayKey => formatApiDate(DateTime.now());

  void _seed() {
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));

    profile = _buildProfile(
      fullName: 'Khôi',
      dob: '2002-05-10',
      gender: Gender.male,
      heightCm: 170,
      weightKg: 65,
      activityLevel: ActivityLevel.moderate,
      goal: Goal.maintain,
      targetWeightKg: 65,
    );

    _add(today, MealType.breakfast, '07:30', [
      _item('Bánh mì trứng', 1, 'ổ', 420, 18, 16, 50),
      _item('Cà phê sữa đá', 1, 'ly', 120, 2, 4, 20),
    ]);
    _add(today, MealType.lunch, '12:15', [
      _item('Cơm tấm sườn', 1, 'dĩa', 650, 32, 22, 78),
      _item('Canh chua', 1, 'chén', 90, 6, 2, 12),
    ]);
    _add(yesterday, MealType.breakfast, '07:00', [
      _item('Phở bò', 1, 'tô', 480, 28, 14, 58),
    ]);
    _add(yesterday, MealType.dinner, '19:00', [
      _item('Cơm gà', 1, 'dĩa', 600, 35, 18, 70),
      _item('Rau muống xào', 1, 'dĩa', 110, 4, 7, 9),
    ]);

    _weights[formatApiDate(yesterday)] = 65.3;
    _weights[formatApiDate(today)] = 65;
  }

  MealItem _item(
    String name,
    double quantity,
    String unit,
    double calories,
    double proteinG,
    double fatG,
    double carbsG,
  ) {
    return MealItem(
      id: _id('item'),
      name: name,
      quantity: quantity,
      unit: unit,
      calories: calories,
      proteinG: proteinG,
      fatG: fatG,
      carbsG: carbsG,
    );
  }

  MealItem _fromInput(MealItemInput input, {String? id}) {
    return MealItem(
      id: id ?? _id('item'),
      name: input.name,
      quantity: input.quantity,
      unit: input.unit,
      calories: input.calories,
      proteinG: input.proteinG,
      fatG: input.fatG,
      carbsG: input.carbsG,
    );
  }

  _DemoMeal _add(
    DateTime date,
    MealType type,
    String? eatenTime,
    List<MealItem> items, {
    String? note,
  }) {
    final key = formatApiDate(date);
    final byType = _meals.putIfAbsent(key, () => {});
    final meal = byType.putIfAbsent(
      type,
      () => _DemoMeal(id: _id('meal'), dateKey: key, type: type),
    );
    meal.items.addAll(items);
    if (eatenTime != null) meal.eatenTime = eatenTime;
    if (note != null) meal.note = note;
    return meal;
  }

  _DemoMeal _find(String mealId) {
    for (final byType in _meals.values) {
      for (final meal in byType.values) {
        if (meal.id == mealId) return meal;
      }
    }
    throw const ApiException(
      code: 'meal_not_found',
      message: 'Không tìm thấy bữa ăn.',
    );
  }

  MealEntry _toEntry(_DemoMeal? meal, MealType type) {
    if (meal == null || meal.items.isEmpty) {
      return MealEntry(
        type: type,
        name: _mealNames[type]!,
        calories: 0,
        fatG: 0,
        carbsG: 0,
        proteinG: 0,
        isFilled: false,
      );
    }
    return MealEntry(
      id: meal.id,
      type: type,
      name: _mealNames[type]!,
      time: meal.eatenTime,
      calories: meal.items.fold(0.0, (s, i) => s + i.calories),
      fatG: meal.items.fold(0.0, (s, i) => s + i.fatG),
      carbsG: meal.items.fold(0.0, (s, i) => s + i.carbsG),
      proteinG: meal.items.fold(0.0, (s, i) => s + i.proteinG),
      isFilled: true,
      items: List.unmodifiable(meal.items),
      score: computeDemoScore(
        mealType: type,
        items: [
          for (final i in meal.items)
            MealItemInput(
              name: i.name,
              calories: i.calories,
              proteinG: i.proteinG,
              fatG: i.fatG,
              carbsG: i.carbsG,
            ),
        ],
        flags: meal.flags.toList(),
        aiQuality: meal.aiQuality,
      ),
    );
  }

  // ── Nutrition ────────────────────────────────────────────────────────────────

  NutritionDayData dayData(DateTime date) {
    _assertHistory(date);
    final key = formatApiDate(date);
    final byType = _meals[key] ?? const {};
    final meals = [
      for (final type in MealType.values) _toEntry(byType[type], type),
    ];
    return NutritionDayData(
      date: DateTime(date.year, date.month, date.day),
      summary: DailyNutrition.fromMeals(meals),
      meals: meals,
      targets: profile.targets,
      weightKg: _weights[key],
    );
  }

  /// Tổng quan tháng: ngày ngoài phạm vi gói → locked thay vì ném lỗi.
  NutritionMonthData monthData(DateTime month) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final historyDays = _limits.history;
    final now = DateTime.now();
    final oldest = historyDays <= 0
        ? null
        : DateTime(now.year, now.month, now.day - (historyDays - 1));
    final days = <MonthDaySummary>[];
    for (var d = 1; d <= daysInMonth; d++) {
      final date = DateTime(month.year, month.month, d);
      if (oldest != null && date.isBefore(oldest)) {
        days.add(MonthDaySummary(date: date, locked: true));
        continue;
      }
      final key = formatApiDate(date);
      final entries = [
        for (final type in MealType.values) _toEntry(_meals[key]?[type], type),
      ];
      days.add(MonthDaySummary(
        date: date,
        totals: DailyNutrition.fromMeals(entries),
        mealCount: entries.where((m) => m.items.isNotEmpty).length,
        weightKg: _weights[key],
      ));
    }
    return NutritionMonthData.fromDays(
      month: month,
      targets: profile.targets,
      days: days,
    );
  }

  /// Dữ liệu trang chủ — tính từ toàn bộ nhật ký demo (xem demo_home.dart).
  HomeSummary homeSummary(DateTime today) {
    final days = <DateTime, DemoDay>{};
    _meals.forEach((key, byType) {
      final entries = [
        for (final type in MealType.values) _toEntry(byType[type], type),
      ];
      final types = {
        for (final m in entries)
          if (m.items.isNotEmpty) m.type,
      };
      if (types.isEmpty) return;
      final d = DateTime.parse(key);
      days[DateTime(d.year, d.month, d.day)] = DemoDay(
        totals: DailyNutrition.fromMeals(entries),
        mealTypes: types,
      );
    });
    return buildDemoHomeSummary(
      today: today,
      days: days,
      weightDates: {
        for (final key in _weights.keys)
          () {
            final d = DateTime.parse(key);
            return DateTime(d.year, d.month, d.day);
          }(),
      },
      targets: profile.targets,
    );
  }

  MealEntry addItems({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required List<MealItemInput> items,
    List<MealFlag> flags = const [],
    int? aiQuality,
  }) {
    final meal = _add(
      date,
      mealType,
      eatenTime,
      [for (final i in items) _fromInput(i)],
      note: note,
    )..flags.addAll(flags);
    // Giống backend: aiQuality gán cho MỌI món trong request — ghi đè của bữa.
    if (aiQuality != null) meal.aiQuality = aiQuality;
    return _toEntry(meal, mealType);
  }

  /// PATCH: client luôn gửi cả 2 field, null nghĩa là xoá (giống backend).
  MealEntry updateMeal(String mealId, {String? eatenTime, String? note}) {
    final meal = _find(mealId)
      ..eatenTime = eatenTime
      ..note = note;
    return _toEntry(meal, meal.type);
  }

  MealEntry updateItem(String mealId, String itemId, MealItemInput input) {
    final meal = _find(mealId);
    final index = meal.items.indexWhere((i) => i.id == itemId);
    if (index < 0) {
      throw const ApiException(
        code: 'meal_item_not_found',
        message: 'Không tìm thấy món ăn.',
      );
    }
    meal.items[index] = _fromInput(input, id: itemId);
    return _toEntry(meal, meal.type);
  }

  /// Xoá món cuối cùng → xoá luôn bữa, trả slot trống (id null) như backend.
  MealEntry deleteItem(String mealId, String itemId) {
    final meal = _find(mealId);
    meal.items.removeWhere((i) => i.id == itemId);
    if (meal.items.isEmpty) {
      _meals[meal.dateKey]?.remove(meal.type);
      return _toEntry(null, meal.type);
    }
    return _toEntry(meal, meal.type);
  }

  void deleteMeal(String mealId) {
    final meal = _find(mealId);
    _meals[meal.dateKey]?.remove(meal.type);
  }

  /// Như GET /meals/frequent: món ghi từ 2 lần trong 60 ngày, gộp theo tên
  /// (không phân biệt hoa thường), khẩu phần lấy theo lần ghi gần nhất.
  List<FrequentFood> frequentFoods(int limit) {
    final from = formatApiDate(
        DateTime.now().subtract(const Duration(days: 59)));
    final latest = <String, (String, MealItem)>{};
    final counts = <String, int>{};
    _meals.forEach((dateKey, byType) {
      if (dateKey.compareTo(from) < 0) return;
      for (final meal in byType.values) {
        for (final item in meal.items) {
          final k = item.name.trim().toLowerCase();
          if (k.isEmpty) continue;
          counts[k] = (counts[k] ?? 0) + 1;
          final prev = latest[k];
          if (prev == null || dateKey.compareTo(prev.$1) >= 0) {
            latest[k] = (dateKey, item);
          }
        }
      }
    });
    final keys = counts.keys.where((k) => counts[k]! >= 2).toList()
      ..sort((a, b) {
        final c = counts[b]!.compareTo(counts[a]!);
        return c != 0 ? c : latest[b]!.$1.compareTo(latest[a]!.$1);
      });
    return [
      for (final k in keys.take(limit.clamp(1, 12)))
        FrequentFood(
          name: latest[k]!.$2.name,
          quantity: latest[k]!.$2.quantity,
          unit: latest[k]!.$2.unit,
          calories: latest[k]!.$2.calories,
          proteinG: latest[k]!.$2.proteinG,
          fatG: latest[k]!.$2.fatG,
          carbsG: latest[k]!.$2.carbsG,
          count: counts[k]!,
        ),
    ];
  }

  FoodAnalysisResult analyzeImage({MealType? mealType}) {
    if (_analyzeUsesToday >= _limits.photo) {
      throw const ApiException(
        code: 'ai_daily_limit_exceeded',
        message: 'Bạn đã dùng hết lượt phân tích ảnh hôm nay',
      );
    }
    _analyzeUsesToday++;
    const items = [
      FoodAnalysisItem(
        name: 'Bún bò Huế',
        quantity: 1,
        unit: 'tô',
        calories: 550,
        proteinG: 30,
        fatG: 18,
        carbsG: 65,
      ),
      FoodAnalysisItem(
        name: 'Rau sống',
        quantity: 1,
        unit: 'dĩa',
        calories: 25,
        proteinG: 1.5,
        fatG: 0.2,
        carbsG: 4.5,
      ),
    ];
    const flags = [MealFlag.vegetables];
    const quality = 10; // demo: điểm chất lượng AI giả định hợp lý
    final resolvedType = mealType ?? _defaultMealType(DateTime.now());
    final score = computeDemoScore(
      mealType: resolvedType,
      items: const [
        MealItemInput(
          name: 'Bún bò Huế',
          quantity: 1,
          unit: 'tô',
          calories: 550,
          proteinG: 30,
          fatG: 18,
          carbsG: 65,
        ),
        MealItemInput(
          name: 'Rau sống',
          quantity: 1,
          unit: 'dĩa',
          calories: 25,
          proteinG: 1.5,
          fatG: 0.2,
          carbsG: 4.5,
        ),
      ],
      flags: flags,
      aiQuality: quality,
    );
    return FoodAnalysisResult(
      food: true,
      description: 'Bún bò Huế (kết quả demo, không gọi AI)',
      items: items,
      flags: flags,
      comment: 'Bún bò Huế đậm đà, thêm rau sống là tròn vị! (demo)',
      mealType: resolvedType,
      score: score,
      quality: quality,
    );
  }

  // ── Chấm điểm bữa ăn (demo only — công thức đơn giản hoá client-side) ────────
  //
  // Backend thật dùng MealScoreCalculator deterministic (xem contract §1.2);
  // bản demo này chỉ mô phỏng đại khái để UI có dữ liệu hợp lý, KHÔNG cần khớp
  // chính xác công thức backend.

  static const _mealBudgetPct = {
    MealType.breakfast: 0.25,
    MealType.lunch: 0.35,
    MealType.dinner: 0.30,
    MealType.snack: 0.10,
  };

  /// Bữa chọn sẵn cho gợi ý: theo giờ; bữa đó đã ghi thì sang bữa chính kế
  /// tiếp chưa ghi, rồi tới bữa phụ (cùng quy tắc với backend).
  static MealType _pickSuggestionMeal(DateTime now, Set<MealType> logged) {
    final byTime = _defaultMealType(now);
    if (!logged.contains(byTime)) return byTime;
    const mains = [MealType.breakfast, MealType.lunch, MealType.dinner];
    final from = byTime == MealType.snack
        ? mains.indexOf(MealType.dinner)
        : mains.indexOf(byTime) + 1;
    for (var i = from; i < mains.length; i++) {
      if (!logged.contains(mains[i])) return mains[i];
    }
    return logged.contains(MealType.snack) ? byTime : MealType.snack;
  }

  static MealType _defaultMealType(DateTime now) {
    final hour = now.hour;
    if (hour >= 5 && hour < 10) return MealType.breakfast;
    if (hour >= 10 && hour < 14) return MealType.lunch;
    if (hour >= 14 && hour < 17) return MealType.snack;
    if (hour >= 17 && hour < 22) return MealType.dinner;
    return MealType.snack;
  }

  MealScore? computeDemoScore({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag> flags = const [],
    int? aiQuality,
  }) {
    final targets = profile.targets;
    if (targets == null || items.isEmpty) return null;

    final totalCalories = items.fold(0.0, (s, i) => s + i.calories);
    final totalProtein = items.fold(0.0, (s, i) => s + i.proteinG);

    final pct = _mealBudgetPct[mealType] ?? 0.25;
    final budgetCalories = targets.calories * pct;
    final budgetProtein = targets.proteinG * pct;

    final calRatio = budgetCalories > 0 ? totalCalories / budgetCalories : 1.0;
    final caloriePoints = (40 - (calRatio - 1).abs() * 40).clamp(0, 40).round();

    final proteinRatio = budgetProtein > 0 ? totalProtein / budgetProtein : 1.0;
    final proteinPoints = (proteinRatio * 15).clamp(0, 15).round();

    final macroBalancePoints =
        (30 - (calRatio - 1).abs() * 20).clamp(0, 30).round();

    final positiveCount = flags.where((f) => f.isPositive).length;
    final negativeCount = flags.where((f) => !f.isPositive).length;
    final qualitySource = aiQuality != null ? 'AI' : 'RULE';
    final qualityPoints = aiQuality != null
        ? aiQuality.clamp(0, 15)
        : (8 + positiveCount * 3 - negativeCount * 3).clamp(0, 15).round();
    final qualityLabel =
        qualitySource == 'AI' ? 'Chất lượng (AI)' : 'Chất lượng';

    final value =
        (caloriePoints + proteinPoints + macroBalancePoints + qualityPoints)
            .clamp(0, 100);

    final MealGrade grade;
    if (value >= 85) {
      grade = MealGrade.a;
    } else if (value >= 70) {
      grade = MealGrade.b;
    } else if (value >= 55) {
      grade = MealGrade.c;
    } else if (value >= 40) {
      grade = MealGrade.d;
    } else {
      grade = MealGrade.f;
    }

    final highlights = <String>[];
    final improvements = <String>[];
    if (caloriePoints >= 32) highlights.add('Lượng calo phù hợp với bữa ăn');
    if (proteinPoints >= 12) highlights.add('Đủ đạm cho bữa ăn');
    if (flags.contains(MealFlag.vegetables)) {
      highlights.add('Có rau xanh, tốt cho tiêu hoá');
    }
    if (caloriePoints < 24) {
      improvements.add(
        calRatio > 1
            ? 'Hơi nhiều năng lượng so với bữa này'
            : 'Năng lượng hơi ít so với bữa này',
      );
    }
    if (proteinPoints < 8) {
      improvements.add('Hơi thiếu đạm — thêm thịt/cá/đậu hũ');
    }
    if (qualitySource == 'AI') {
      if (aiQuality! >= 12) highlights.add('Món ăn chất lượng tốt');
      if (aiQuality <= 6) {
        improvements
            .add('Chất lượng món chưa tốt — thêm rau, bớt chiên rán/đồ ngọt');
      }
    } else if (flags.contains(MealFlag.fried)) {
      improvements.add('Món chiên rán nhiều dầu — thử món luộc/hấp');
    }

    return MealScore(
      value: value,
      grade: grade,
      breakdown: [
        MealScoreBreakdownItem(
          key: 'CALORIES',
          label: 'Năng lượng',
          points: caloriePoints,
          max: 40,
        ),
        MealScoreBreakdownItem(
          key: 'MACRO_BALANCE',
          label: 'Cân bằng macro',
          points: macroBalancePoints,
          max: 30,
        ),
        MealScoreBreakdownItem(
          key: 'PROTEIN',
          label: 'Đạm',
          points: proteinPoints,
          max: 15,
        ),
        MealScoreBreakdownItem(
          key: 'QUALITY',
          label: qualityLabel,
          points: qualityPoints,
          max: 15,
        ),
      ],
      highlights: highlights.take(3).toList(),
      improvements: improvements.take(3).toList(),
      mealBudgetCalories: budgetCalories.round(),
      qualitySource: qualitySource,
    );
  }

  // ── Gợi ý món còn thiếu (demo — canned) ──────────────────────────────────────

  int _suggestionUsesToday = 0;
  int get _suggestionDailyLimit => _limits.suggestion;

  SuggestionsResult suggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  }) {
    final day = dayData(date);
    final logged = {
      for (final m in day.meals)
        if (m.isFilled) m.type,
    };
    final type = mealType ?? _pickSuggestionMeal(DateTime.now(), logged);
    final targets = profile.targets;
    if (targets == null) {
      throw const ApiException(
        code: 'profile_incomplete',
        message: 'Vui lòng hoàn thiện hồ sơ sức khỏe trước',
      );
    }
    if (_suggestionUsesToday >= _suggestionDailyLimit) {
      throw const ApiException(
        code: 'ai_suggestion_limit_exceeded',
        message: 'Bạn đã dùng hết lượt gợi ý món hôm nay',
      );
    }

    final pct = _mealBudgetPct[type] ?? 0.25;
    final consumed = day.summary;
    final remainingCalories =
        (targets.calories - consumed.calories).clamp(0.0, double.infinity);
    final remainingProtein =
        (targets.proteinG - consumed.proteinG).clamp(0.0, double.infinity);
    final remainingFat =
        (targets.fatG - consumed.fatG).clamp(0.0, double.infinity);
    final remainingCarbs =
        (targets.carbsG - consumed.carbsG).clamp(0.0, double.infinity);

    final remaining = SuggestionRemaining(
      calories: remainingCalories,
      proteinG: remainingProtein,
      fatG: remainingFat,
      carbsG: remainingCarbs,
    );

    if (remainingCalories < 100) {
      return SuggestionsResult(
        date: formatApiDate(date),
        mealType: type,
        remaining: remaining,
        summary: 'Bạn đã gần đủ năng lượng hôm nay, không cần ăn thêm nhiều.',
        suggestions: const [],
        loggedMealTypes: logged,
        remainingToday: _suggestionDailyLimit - _suggestionUsesToday,
        cached: false,
      );
    }

    // Bữa này đã ghi món rồi → giống backend: báo đủ, không cố gợi ý thêm.
    if (logged.contains(type)) {
      return SuggestionsResult(
        date: formatApiDate(date),
        mealType: type,
        remaining: remaining,
        summary: 'Bữa này bạn đã ăn đủ, không cần bổ sung thêm.',
        suggestions: const [],
        remainingToday: _suggestionDailyLimit - _suggestionUsesToday,
        cached: false,
        loggedMealTypes: logged,
      );
    }

    // Demo: mỗi lần gọi (kể cả lần đầu) đều tốn 1 lượt — không mô phỏng cache
    // Redis thật của backend.
    _suggestionUsesToday++;

    final budgetCalories = targets.calories * pct;
    final suggestions = <NutritionSuggestion>[
      NutritionSuggestion(
        name: 'Cơm gà luộc',
        quantity: 1,
        unit: 'dĩa',
        calories: (budgetCalories * 0.9).clamp(200, 700),
        proteinG:
            remainingProtein > 0 ? (remainingProtein * 0.6).clamp(15, 45) : 30,
        fatG: 12,
        carbsG: 60,
        reason: 'Nhiều đạm nạc, vừa đủ năng lượng còn lại',
      ),
      const NutritionSuggestion(
        name: 'Salad rau củ trộn dầu ô liu',
        quantity: 1,
        unit: 'dĩa',
        calories: 180,
        proteinG: 5,
        fatG: 9,
        carbsG: 18,
        reason: 'Bổ sung chất xơ và vitamin, ít calo',
      ),
      const NutritionSuggestion(
        name: 'Sữa chua không đường',
        quantity: 1,
        unit: 'hộp',
        calories: 100,
        proteinG: 6,
        fatG: 3,
        carbsG: 12,
        reason: 'Tốt cho tiêu hoá, bổ sung canxi',
      ),
    ];

    return SuggestionsResult(
      date: formatApiDate(date),
      mealType: type,
      remaining: remaining,
      summary: remainingProtein >= 20
          ? 'Bạn còn thiếu khoảng ${remainingProtein.toStringAsFixed(0)}g đạm — ưu tiên món giàu protein, ít dầu mỡ.'
          : 'Bạn còn khoảng ${remainingCalories.toStringAsFixed(0)} kcal — có thể bổ sung thêm rau củ và đạm nạc.',
      suggestions: suggestions,
      remainingToday: _suggestionDailyLimit - _suggestionUsesToday,
      cached: false,
      loggedMealTypes: logged,
    );
  }

  // ── AI Coach (demo — canned replies) ─────────────────────────────────────────

  final List<CoachMessage> _coachMessages = [];
  int _coachUsesToday = 0;
  int get coachDailyLimit => _limits.coach;
  int _coachNextId = 1;

  static const _coachCannedReplies = [
    'Hôm nay bạn ăn khá cân đối rồi đó! Cố gắng uống đủ nước và ngủ sớm nhé.\n'
        '- Ưu tiên rau xanh trong bữa tối\n'
        '- Hạn chế đồ chiên rán buổi tối',
    'Tối nay bạn có thể ăn ức gà áp chảo với rau củ hấp, vừa nhẹ bụng vừa đủ đạm.\n'
        '- Ức gà luộc/áp chảo\n'
        '- Rau củ hấp\n'
        '- Tránh nước ngọt có gas',
    'Tuần này lượng đạm của bạn hơi thấp so với mục tiêu. Thử thêm trứng, đậu hũ hoặc cá vào các bữa nhé.\n'
        '- Thêm 1-2 quả trứng vào bữa sáng\n'
        '- Ăn cá 2-3 lần/tuần',
    'Để ăn đủ protein, bạn nên chia đều đạm vào 3 bữa chính thay vì dồn vào 1 bữa.\n'
        '- Bữa sáng: trứng, sữa, yến mạch\n'
        '- Bữa trưa/tối: thịt nạc, cá, đậu hũ\n'
        '- Bữa phụ: sữa chua, hạt',
  ];

  CoachMessagesPage coachMessages({String? before, int limit = 30}) {
    var list = List<CoachMessage>.from(_coachMessages);
    var historyLocked = false;
    if (_limits.coachHistory > 0) {
      final cutoff =
          DateTime.now().subtract(Duration(days: _limits.coachHistory));
      final visible = list.where((m) => !m.createdAt.isBefore(cutoff)).toList();
      historyLocked = visible.length < list.length;
      list = visible;
    }
    if (before != null) {
      final idx = list.indexWhere((m) => m.id == before);
      if (idx >= 0) list = list.sublist(0, idx);
    }
    final hasMore = list.length > limit;
    final page = hasMore ? list.sublist(list.length - limit) : list;
    return CoachMessagesPage(
      items: page,
      hasMore: hasMore,
      remainingToday:
          (coachDailyLimit - _coachUsesToday).clamp(0, coachDailyLimit),
      dailyLimit: coachDailyLimit,
      historyLocked: historyLocked && !hasMore,
    );
  }

  SendCoachMessageResult sendCoachMessage(String content) {
    if (_coachUsesToday >= coachDailyLimit) {
      throw const ApiException(
        code: 'ai_coach_limit_exceeded',
        message: 'Bạn đã dùng hết lượt hỏi AI Coach hôm nay',
      );
    }
    final now = DateTime.now();
    final userMsg = CoachMessage(
      id: 'demo-coach-${_coachNextId++}',
      role: CoachRole.user,
      content: content,
      createdAt: now,
    );
    final reply =
        _coachCannedReplies[_coachMessages.length % _coachCannedReplies.length];
    final assistantMsg = CoachMessage(
      id: 'demo-coach-${_coachNextId++}',
      role: CoachRole.assistant,
      content: reply,
      createdAt: now.add(const Duration(seconds: 1)),
    );
    _coachMessages.addAll([userMsg, assistantMsg]);
    _coachUsesToday++;
    return SendCoachMessageResult(
      userMessage: userMsg,
      assistantMessage: assistantMsg,
      remainingToday: coachDailyLimit - _coachUsesToday,
    );
  }

  void clearCoachHistory() {
    _coachMessages.clear();
  }

  // ── Gói Free/Pro (demo) ──────────────────────────────────────────────────────
  // Tài khoản demo bắt đầu ở gói FREE để thử được luồng nâng cấp. "Thanh toán" trong
  // demo chỉ đổi state in-memory này.

  static const _freeLimits =
      (photo: 3, suggestion: 1, coach: 5, history: 30, coachHistory: 7);
  static const _proLimits =
      (photo: 30, suggestion: 20, coach: 20, history: 0, coachHistory: 0);

  DateTime? _proExpiresAt;
  PlanSource? _proSource;
  int _analyzeUsesToday = 0;
  final Map<String, ({CheckoutSession session, DateTime createdAt})>
      _checkouts = {};
  final Set<String> _paidCheckouts = {};

  /// Thời gian giả lập user quét QR và chuyển khoản. Test đặt về zero để
  /// đơn được xác nhận ngay.
  @visibleForTesting
  Duration qrConfirmDelay = const Duration(seconds: 8);

  bool get _isPro =>
      _proExpiresAt != null && _proExpiresAt!.isAfter(DateTime.now());

  ({int photo, int suggestion, int coach, int history, int coachHistory})
      get _limits => _isPro ? _proLimits : _freeLimits;

  void _assertHistory(DateTime date) {
    final days = _limits.history;
    if (days <= 0) return;
    final now = DateTime.now();
    final oldest = DateTime(now.year, now.month, now.day - (days - 1));
    if (DateTime(date.year, date.month, date.day).isBefore(oldest)) {
      throw ApiException(
        code: 'pro_required',
        message: 'Gói Free chỉ xem được $days ngày gần nhất. '
            'Nâng cấp Pro để xem toàn bộ lịch sử.',
      );
    }
  }

  static Quota _quota(int limit, int used) {
    final u = used.clamp(0, limit);
    return Quota(limit: limit, used: u, remaining: limit - u);
  }

  Entitlements entitlements() {
    final l = _limits;
    return Entitlements(
      plan: _isPro ? PlanType.pro : PlanType.free,
      source: _isPro ? _proSource : null,
      expiresAt: _isPro ? _proExpiresAt : null,
      photoAnalysis: _quota(l.photo, _analyzeUsesToday),
      suggestion: _quota(l.suggestion, _suggestionUsesToday),
      coach: _quota(l.coach, _coachUsesToday),
      historyDays: l.history,
      coachHistoryDays: l.coachHistory,
    );
  }

  CheckoutSession createCheckout(BillingCycle cycle, PaymentMethod method) {
    final now = DateTime.now();
    final id = _id('checkout');
    final code = 'SNAF${now.millisecondsSinceEpoch % 1000000}';
    final session = CheckoutSession(
      id: id,
      cycle: cycle,
      method: method,
      amount: cycle.price,
      expiresAt: now.add(const Duration(minutes: 15)),
      expiresInSeconds: 15 * 60,
      qrPayload: method.showsQr
          ? 'DEMO|KHONG-PHAI-MA-THAT|0000000000|${cycle.price}|$code'
          : null,
      redirectUrl: method.showsQr ? null : 'https://example.com/pay/$id',
      bankName: 'Ngân hàng DEMO',
      accountNumber: '0000000000',
      accountName: 'SNAF DEMO',
      transferNote: code,
    );
    _checkouts[id] = (session: session, createdAt: now);
    return session;
  }

  /// Demo: đơn tự chuyển sang "đã thanh toán" sau ~8 giây (giả lập user quét
  /// QR và chuyển khoản).
  CheckoutStatus checkoutStatus(String id) {
    if (_paidCheckouts.contains(id)) return CheckoutStatus.paid;
    final entry = _checkouts[id];
    if (entry == null) return CheckoutStatus.canceled;
    final now = DateTime.now();
    if (now.isAfter(entry.session.expiresAt)) return CheckoutStatus.expired;
    if (now.difference(entry.createdAt) < qrConfirmDelay) {
      return CheckoutStatus.pending;
    }

    // Đang Pro thì cộng nối tiếp vào hạn hiện tại.
    final start = _isPro ? _proExpiresAt! : now;
    _proExpiresAt = DateTime(
        start.year,
        start.month + entry.session.cycle.months,
        start.day,
        start.hour,
        start.minute);
    _proSource = PlanSource.payment;
    _checkouts.remove(id);
    _paidCheckouts.add(id);
    return CheckoutStatus.paid;
  }

  void cancelCheckout(String id) => _checkouts.remove(id);

  // ── Profile ──────────────────────────────────────────────────────────────────

  HealthProfile updateProfile(ProfileUpdateInput input) {
    profile = _buildProfile(
      fullName: input.fullName ?? profile.fullName,
      dob: input.dob,
      gender: input.gender,
      heightCm: input.heightCm,
      weightKg: input.weightKg,
      activityLevel: input.activityLevel,
      goal: input.goal,
      targetWeightKg: input.targetWeightKg,
    );
    _weights[_todayKey] = input.weightKg;
    return profile;
  }

  WeightLogEntry updateWeight(DateTime date, double weightKg) {
    final key = formatApiDate(date);
    _weights[key] = weightKg;
    // Như backend: chỉ khi đây là log mới nhất mới đồng bộ cân nặng hồ sơ.
    final latestKey =
        _weights.keys.reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    if (key == latestKey) {
      profile = _buildProfile(
        fullName: profile.fullName,
        dob: profile.dob!,
        gender: profile.gender!,
        heightCm: profile.heightCm!,
        weightKg: weightKg,
        activityLevel: profile.activityLevel!,
        goal: profile.goal!,
        targetWeightKg: profile.targetWeightKg,
      );
    }
    return WeightLogEntry(date: key, weightKg: weightKg);
  }

  HealthProfile _buildProfile({
    required String? fullName,
    required String dob,
    required Gender gender,
    required double heightCm,
    required double weightKg,
    required ActivityLevel activityLevel,
    required Goal goal,
    required double? targetWeightKg,
  }) {
    final age = _ageFrom(dob);
    return HealthProfile(
      fullName: fullName,
      email: kDemoEmail,
      dob: dob,
      age: age,
      gender: gender,
      heightCm: heightCm,
      weightKg: weightKg,
      activityLevel: activityLevel,
      goal: goal,
      targetWeightKg: targetWeightKg,
      completed: true,
      targets: _calculateTargets(
        age: age,
        gender: gender,
        heightCm: heightCm,
        weightKg: weightKg,
        activityLevel: activityLevel,
        goal: goal,
      ),
    );
  }

  static int _ageFrom(String dob) {
    final birth = DateTime.parse(dob);
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }

  // Cùng công thức với NutritionTargetCalculator phía backend (Mifflin-St Jeor).
  static NutritionTargets _calculateTargets({
    required int age,
    required Gender gender,
    required double heightCm,
    required double weightKg,
    required ActivityLevel activityLevel,
    required Goal goal,
  }) {
    const bmrOffset = {Gender.male: 5, Gender.female: -161, Gender.other: -78};
    const multiplier = {
      ActivityLevel.sedentary: 1.2,
      ActivityLevel.light: 1.375,
      ActivityLevel.moderate: 1.55,
      ActivityLevel.active: 1.725,
      ActivityLevel.veryActive: 1.9,
    };
    const adjustment = {Goal.lose: -500, Goal.maintain: 0, Goal.gain: 300};

    final bmr = 10 * weightKg + 6.25 * heightCm - 5 * age + bmrOffset[gender]!;
    final tdee = bmr * multiplier[activityLevel]!;
    final raw = (tdee + adjustment[goal]!).clamp(1200.0, double.infinity);
    final calories = (raw / 10).round() * 10.0;
    final proteinG = 1.8 * weightKg;
    final fatG = calories * 0.25 / 9;
    final carbsG =
        ((calories - proteinG * 4 - fatG * 9) / 4).clamp(0.0, double.infinity);
    return NutritionTargets(
      calories: calories,
      proteinG: proteinG.roundToDouble(),
      fatG: fatG.roundToDouble(),
      carbsG: carbsG.roundToDouble(),
    );
  }
}

class _DemoMeal {
  _DemoMeal({required this.id, required this.dateKey, required this.type});

  final String id;
  final String dateKey;
  final MealType type;
  final List<MealItem> items = [];
  final Set<MealFlag> flags = {};
  int? aiQuality;
  String? eatenTime;
  String? note;
}
