import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/daily_nutrition.dart';
import '../data/models/home_summary.dart';
import '../data/models/meal_entry.dart';
import '../data/repositories/home_repository.dart';
import '../data/repositories/nutrition_repository.dart' show formatApiDate;
import 'auth_provider.dart';
import 'demo_provider.dart';
import 'nutrition_provider.dart';

/// Updated on foreground resume when the calendar day changes.
final currentDayProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoHomeRepository(ref.watch(demoStoreProvider));
  }
  return DioHomeRepository(ref.read(apiClientProvider));
});

/// Dữ liệu trang chủ (tóm tắt hôm nay, chuỗi ngày, điểm, nhiệm vụ, huy hiệu).
///
/// Watch auth để tải lại khi đổi tài khoản. NutritionDayNotifier invalidate
/// provider này sau mỗi lần thêm/sửa/xoá món hoặc ghi cân nặng, nên điểm và
/// nhiệm vụ luôn khớp nhật ký.
final homeSummaryProvider = FutureProvider<HomeSummary?>((ref) async {
  final today = ref.watch(currentDayProvider);
  final isAuth = ref.watch(authNotifierProvider).valueOrNull ?? false;
  if (!isAuth) return null;
  return ref.watch(homeRepositoryProvider).getSummary(today);
});

/// Chi tiết hôm nay cho Home (ảnh + kcal từng bữa, điểm bữa, cân nặng hôm nay).
/// Tải lại theo [homeSummaryProvider] — mọi thay đổi món/cân nặng đều
/// invalidate nó — nên không cần chỗ nào invalidate riêng.
final homeTodayDayProvider = FutureProvider<NutritionDayData?>((ref) async {
  final today = ref.watch(currentDayProvider);
  final summary = await ref.watch(homeSummaryProvider.future);
  if (summary == null) return null;
  return ref.watch(nutritionRepositoryProvider).getDayData(today);
});

/// Món hay ăn cho thẻ "Ghi nhanh". Cũng tải lại theo [homeSummaryProvider]
/// (vừa ghi thêm món thì danh sách/khẩu phần có thể đổi).
final frequentFoodsProvider = FutureProvider<List<FrequentFood>>((ref) async {
  final summary = await ref.watch(homeSummaryProvider.future);
  if (summary == null) return const [];
  return ref.watch(nutritionRepositoryProvider).getFrequentFoods();
});

/// Tổng quan theo ngày của tháng này + tháng trước, tra theo "yyyy-MM-dd" —
/// đủ cho chuỗi tuần, tổng kết 14 ngày và cân nặng 30 ngày ở Home. Không tự tải
/// lại theo món mới (hôm nay đã có streak.loggedToday); ghi cân / kéo làm mới
/// thì invalidate.
final homeDayMapProvider =
    FutureProvider<Map<String, MonthDaySummary>>((ref) async {
  final now = ref.watch(currentDayProvider);
  final isAuth = ref.watch(authNotifierProvider).valueOrNull ?? false;
  if (!isAuth) return const {};
  final repo = ref.watch(nutritionRepositoryProvider);
  final months = await Future.wait([
    repo.getMonthData(DateTime(now.year, now.month - 1)),
    repo.getMonthData(DateTime(now.year, now.month)),
  ]);
  return {
    for (final m in months)
      for (final d in m.days) formatApiDate(d.date): d,
  };
});

/// Câu hỏi chờ điền sẵn vào ô chat AI Coach (đặt từ thẻ nhận xét ở Home, màn
/// Coach đọc rồi xoá).
final coachDraftProvider = StateProvider<String?>((_) => null);
