import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo/demo_review_repository.dart';
import '../data/models/app_review.dart';
import '../data/repositories/review_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

// ── Repository provider ────────────────────────────────────────────────────────

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  if (ref.watch(demoSessionProvider)) return DemoReviewRepository();
  return DioReviewRepository(ref.read(apiClientProvider));
});

// ── Đánh giá của tôi (cache) ──────────────────────────────────────────────────

/// Đánh giá của user (null = chưa đánh giá). Hồ sơ, sheet đánh giá và prompt
/// host dùng chung cache này; sau khi gửi gọi [MyReviewNotifier.set] để cập
/// nhật. Chưa đăng nhập → null, không gọi API.
final myReviewProvider =
    AsyncNotifierProvider<MyReviewNotifier, AppReview?>(MyReviewNotifier.new);

class MyReviewNotifier extends AsyncNotifier<AppReview?> {
  @override
  Future<AppReview?> build() async {
    final authed = ref.watch(authNotifierProvider).valueOrNull ?? false;
    if (!authed) return null;
    return ref.watch(reviewRepositoryProvider).getMine();
  }

  /// Ghi đè cache bằng đánh giá vừa gửi.
  void set(AppReview? review) => state = AsyncData(review);
}

/// Số sao đã chấm (1-5) để hiện ở dòng "Đánh giá Snaf" trong Hồ sơ; null khi
/// chưa đánh giá, đang tải hoặc lỗi.
final myReviewRatingProvider = Provider<int?>(
  (ref) => ref.watch(myReviewProvider).valueOrNull?.rating,
);
