import '../models/app_review.dart';
import '../repositories/review_repository.dart';

// ── Đánh giá app cho tài khoản demo ───────────────────────────────────────────
// Giữ đánh giá trong bộ nhớ (mất khi tắt app), không gọi backend. Ảnh chỉ trả
// key giả — không có URL nên ô ảnh cũ hiện icon ảnh hỏng, đủ cho demo.

class DemoReviewRepository implements ReviewRepository {
  AppReview? _mine;
  int _nextImage = 1;

  Future<T> _fake<T>(T Function() compute) async {
    await Future.delayed(const Duration(milliseconds: 250));
    return compute();
  }

  @override
  Future<AppReview?> getMine() => _fake(() => _mine);

  @override
  Future<ReviewImage> uploadImage(String path) =>
      _fake(() => ReviewImage(key: 'tmp/demo-review-${_nextImage++}.jpg'));

  @override
  Future<AppReview?> submit({
    required int rating,
    required String comment,
    required List<String> imageKeys,
  }) =>
      _fake(() {
        final text = comment.trim();
        return _mine = AppReview(
          rating: rating,
          comment: text.isEmpty ? null : text,
          images: [for (final k in imageKeys) ReviewImage(key: k)],
          updatedAt: DateTime.now().toIso8601String(),
        );
      });
}
