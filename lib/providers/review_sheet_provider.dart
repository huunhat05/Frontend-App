import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_messages.dart';
import '../data/models/api_response.dart';
import '../data/models/app_review.dart';
import '../data/repositories/review_repository.dart';
import '../utils/review_prompt.dart';
import 'review_provider.dart';

@immutable
class ReviewSheetState {
  /// Đang gửi đánh giá (khoá nút gửi, hiện loading).
  final bool sending;

  const ReviewSheetState({this.sending = false});
}

/// Kết quả tải đánh giá cũ khi mở sheet.
@immutable
class ExistingReviewResult {
  /// false = tải lỗi (sheet vẫn dùng được, chỉ không điền sẵn).
  final bool ok;

  /// Đánh giá cũ; null = chưa đánh giá.
  final AppReview? review;

  const ExistingReviewResult.loaded(this.review) : ok = true;
  const ExistingReviewResult.failed()
      : ok = false,
        review = null;
}

enum ReviewSubmitStatus {
  /// Đã gửi và ghi cache.
  sent,

  /// Bỏ qua: đang gửi dở, hoặc tài khoản đã đổi trong lúc gửi.
  ignored,

  /// Lỗi → toast lỗi với [ReviewSubmitResult.message].
  failed,
}

@immutable
class ReviewSubmitResult {
  final ReviewSubmitStatus status;
  final String? message;

  const ReviewSubmitResult(this.status, [this.message]);
}

final reviewSheetProvider =
    NotifierProvider.autoDispose<ReviewSheetNotifier, ReviewSheetState>(
        ReviewSheetNotifier.new);

/// Logic của sheet đánh giá: tải đánh giá cũ, upload ảnh, gửi đánh giá. Form
/// (sao, chip, góp ý) và toast do widget giữ.
///
/// Sheet có thể đóng khi lời gọi mạng còn bay: mọi dependency được chốt TRƯỚC
/// await nên kết quả vẫn ghi cache và trả về cho widget (widget dùng context
/// của màn mở sheet để toast), không đụng tới [ref] sau khi dispose.
class ReviewSheetNotifier extends AutoDisposeNotifier<ReviewSheetState> {
  bool _alive = true;
  late ReviewRepository _repo;

  @override
  ReviewSheetState build() {
    _alive = true;
    _repo = ref.read(reviewRepositoryProvider);
    ref.onDispose(() => _alive = false);
    return const ReviewSheetState();
  }

  /// Upload 1 ảnh đính kèm (gọi được cả khi sheet đã đóng).
  Future<ReviewImage> uploadImage(String path) => _repo.uploadImage(path);

  /// Đánh giá cũ: lấy từ cache [myReviewProvider] (đã kiểm tra `hasValue` ở
  /// widget), gọi API nếu chưa có. Trả null nếu sheet đã đóng giữa chừng.
  Future<ExistingReviewResult?> loadExisting({required bool retry}) async {
    if (retry) ref.invalidate(myReviewProvider);
    final email = await reviewPromptEmail();
    try {
      final r = await ref.read(myReviewProvider.future);
      if (!_alive) return null;
      if (r != null) unawaited(markReviewed(email));
      return ExistingReviewResult.loaded(r);
    } catch (_) {
      if (!_alive) return null;
      return const ExistingReviewResult.failed();
    }
  }

  /// [comment] đã ghép lựa chọn nhanh + góp ý (xem `joinReviewComment`).
  Future<ReviewSubmitResult> submit({
    required int rating,
    required String comment,
    required List<String> imageKeys,
  }) async {
    if (state.sending) return const ReviewSubmitResult(ReviewSubmitStatus.ignored);
    state = const ReviewSheetState(sending: true);
    // Chốt trước await: sheet có thể bị đóng giữa chừng (ref không dùng được nữa).
    final repo = ref.read(reviewRepositoryProvider);
    final cache = ref.read(myReviewProvider.notifier);
    final email = await reviewPromptEmail();
    try {
      final r = await repo.submit(
        rating: rating,
        comment: comment,
        imageKeys: imageKeys,
      );
      // Đã đăng xuất / đổi tài khoản trong lúc gửi → không ghi cache, cờ của người khác.
      if (await reviewPromptEmail() != email) {
        return const ReviewSubmitResult(ReviewSubmitStatus.ignored);
      }
      cache.set(r ??
          AppReview(
            rating: rating,
            comment: comment.isEmpty ? null : comment,
            images: [for (final k in imageKeys) ReviewImage(key: k)],
          ));
      unawaited(markReviewed(email));
      return const ReviewSubmitResult(ReviewSubmitStatus.sent);
    } on ApiException catch (e) {
      return ReviewSubmitResult(ReviewSubmitStatus.failed, e.friendlyMessage);
    } catch (_) {
      return const ReviewSubmitResult(
          ReviewSubmitStatus.failed, AppMessages.genericError);
    } finally {
      if (_alive) state = const ReviewSheetState();
    }
  }
}
