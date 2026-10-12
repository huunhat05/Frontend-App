import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/home_summary.dart';
import '../data/repositories/home_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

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
  final isAuth = ref.watch(authNotifierProvider).valueOrNull ?? false;
  if (!isAuth) return null;
  return ref.watch(homeRepositoryProvider).getSummary(DateTime.now());
});

/// Câu hỏi chờ điền sẵn vào ô chat AI Coach (đặt từ thẻ nhận xét ở Home, màn
/// Coach đọc rồi xoá).
final coachDraftProvider = StateProvider<String?>((_) => null);
