import 'package:snaf/data/models/app_review.dart';
import 'package:snaf/data/models/coach_message.dart';
import 'package:snaf/data/models/daily_nutrition.dart';
import 'package:snaf/data/models/health_profile.dart';
import 'package:snaf/data/models/home_summary.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/data/models/suggestion.dart';
import 'package:snaf/data/repositories/coach_repository.dart';
import 'package:snaf/data/repositories/home_repository.dart';
import 'package:snaf/data/repositories/nutrition_repository.dart';
import 'package:snaf/data/repositories/profile_repository.dart';
import 'package:snaf/data/repositories/review_repository.dart';

// Repository giả dùng chung cho widget test: trả dữ liệu cố định, không gọi
// mạng. Phương thức nào test không dùng thì rơi vào noSuchMethod (ném lỗi).

const kTestTargets = NutritionTargets(
  calories: 2000,
  proteinG: 100,
  fatG: 60,
  carbsG: 250,
);

const kTestProfile = HealthProfile(
  fullName: 'An',
  email: 'an@snaf.vn',
  dob: '1995-05-05',
  age: 30,
  gender: Gender.male,
  heightCm: 170,
  weightKg: 65,
  activityLevel: ActivityLevel.moderate,
  goal: Goal.maintain,
  targetWeightKg: 65,
  completed: true,
  targets: kTestTargets,
);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

const _mealNames = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

class FakeNutritionRepository implements NutritionRepository {
  @override
  Future<NutritionDayData> getDayData(DateTime date) async {
    final meals = [
      for (final t in MealType.values)
        MealEntry(
          type: t,
          name: _mealNames[t]!,
          calories: 0,
          fatG: 0,
          carbsG: 0,
          proteinG: 0,
          isFilled: false,
        ),
    ];
    return NutritionDayData(
      date: _day(date),
      summary: DailyNutrition.fromMeals(meals),
      meals: meals,
      targets: kTestTargets,
    );
  }

  @override
  Future<NutritionMonthData> getMonthData(DateTime month) async {
    final n = DateTime(month.year, month.month + 1, 0).day;
    return NutritionMonthData.fromDays(
      month: month,
      targets: kTestTargets,
      days: [
        for (var d = 1; d <= n; d++)
          MonthDaySummary(
            date: DateTime(month.year, month.month, d),
            totals: d % 2 == 0
                ? const DailyNutrition(
                    calories: 1800, fatG: 50, carbsG: 220, proteinG: 90)
                : null,
            mealCount: d % 2 == 0 ? 3 : 0,
          ),
      ],
    );
  }

  @override
  Future<SuggestionsResult> getSuggestions({
    required DateTime date,
    MealType? mealType,
    bool refresh = false,
  }) async {
    return SuggestionsResult(
      date: '${date.year}-${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
      mealType: mealType ?? MealType.lunch,
      remaining: const SuggestionRemaining(
          calories: 600, proteinG: 40, fatG: 20, carbsG: 70),
      summary: 'Bạn còn thiếu đạm.',
      suggestions: const [
        NutritionSuggestion(
          name: 'Ức gà luộc',
          quantity: 100,
          unit: 'g',
          calories: 165,
          proteinG: 31,
          fatG: 3,
          carbsG: 0,
          reason: 'Giàu đạm, ít béo.',
        ),
      ],
      remainingToday: 2,
      loggedMealTypes: const {MealType.breakfast},
    );
  }

  @override
  Future<List<FrequentFood>> getFrequentFoods({int limit = 6}) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeHomeRepository implements HomeRepository {
  @override
  Future<HomeSummary> getSummary(DateTime today) async {
    HomeAchievement ach(String code, String title) => HomeAchievement(
          code: code,
          title: title,
          description: title,
          progress: 0,
          target: 1,
          unlocked: false,
        );
    return HomeSummary(
      date: _day(today),
      today: const HomeToday(
        totals: DailyNutrition(calories: 0, fatG: 0, carbsG: 0, proteinG: 0),
        targets: kTestTargets,
        loggedMealTypes: {},
        weightLogged: false,
      ),
      streak: const HomeStreak(current: 0, best: 0, loggedToday: false),
      points: const HomePoints(total: 0, today: 0, todayMax: 40),
      missions: const [
        HomeMission(
          code: 'FIRST_MEAL',
          title: 'Ghi bữa đầu tiên',
          description: 'Ghi ít nhất một bữa ăn trong hôm nay.',
          points: 10,
          progress: 0,
          target: 1,
          unit: 'bữa',
          completed: false,
        ),
      ],
      achievements: [ach('FIRST_LOG', 'Khởi đầu'), ach('STREAK_3', 'Giữ nhịp')],
      insight: const HomeInsight(
        tone: InsightTone.info,
        message: 'Thử thêm trứng vào bữa hôm nay.',
        coachPrompt: 'Mình nên bổ sung món gì?',
      ),
    );
  }
}

class FakeProfileRepository implements ProfileRepository {
  @override
  Future<HealthProfile> getProfile() async => kTestProfile;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReviewRepository implements ReviewRepository {
  @override
  Future<AppReview?> getMine() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Coach giả có trạng thái: đếm lượt dùng trong ngày, đổi [dailyLimit] để mô
/// phỏng đổi gói (Free hết lượt -> Pro còn lượt).
class FakeCoachRepository implements CoachRepository {
  FakeCoachRepository({this.dailyLimit = 5, this.used = 0});

  int dailyLimit;
  int used;
  bool historyLocked = false;
  final _messages = <CoachMessage>[];

  @override
  Future<CoachMessagesPage> getMessages({String? before, int limit = 30}) async {
    return CoachMessagesPage(
      items: List.of(_messages),
      hasMore: false,
      remainingToday: (dailyLimit - used).clamp(0, dailyLimit),
      dailyLimit: dailyLimit,
      historyLocked: historyLocked,
    );
  }

  @override
  Future<SendCoachMessageResult> sendMessage(String content) async {
    used++;
    final now = DateTime.now();
    final user = CoachMessage(
        id: 'u$used', role: CoachRole.user, content: content, createdAt: now);
    final bot = CoachMessage(
        id: 'a$used',
        role: CoachRole.assistant,
        content: 'Trả lời thử',
        createdAt: now.add(const Duration(seconds: 1)));
    _messages.addAll([user, bot]);
    return SendCoachMessageResult(
      userMessage: user,
      assistantMessage: bot,
      remainingToday: (dailyLimit - used).clamp(0, dailyLimit),
    );
  }

  @override
  Future<void> clearHistory() async => _messages.clear();
}
