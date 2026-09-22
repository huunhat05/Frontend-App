import 'package:flutter/foundation.dart';

import '../models/api_response.dart';
import '../models/daily_nutrition.dart';
import '../models/food_analysis.dart';
import '../models/health_profile.dart';
import '../models/meal_entry.dart';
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
    );
  }

  // ── Nutrition ────────────────────────────────────────────────────────────────

  NutritionDayData dayData(DateTime date) {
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

  MealEntry addItems({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required List<MealItemInput> items,
  }) {
    final meal = _add(
      date,
      mealType,
      eatenTime,
      [for (final i in items) _fromInput(i)],
      note: note,
    );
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

  FoodAnalysisResult analyzeImage() {
    return const FoodAnalysisResult(
      food: true,
      description: 'Bún bò Huế (kết quả demo, không gọi AI)',
      items: [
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
      ],
    );
  }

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
  String? eatenTime;
  String? note;
}
