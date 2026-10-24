import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/review_provider.dart';
import '../../utils/review_prompt.dart';
import 'review_sheet.dart';

// Mở lời mời đánh giá khi đã "đến lúc" (xem utils/review_prompt) và người dùng
// đang ở trang chủ — chờ toast "Đã lưu bữa ăn" xong mới hiện, không chồng lên.

const _kDelay = Duration(milliseconds: 1800);

class ReviewPromptHost extends ConsumerStatefulWidget {
  /// true khi tab Trang chủ đang hiện (và không có route/sheet nào phủ lên) —
  /// do MainShell tính. Đổi sang false thì huỷ lượt chờ, true lại thì chờ lại.
  final bool active;

  const ReviewPromptHost({super.key, required this.active});

  @override
  ConsumerState<ReviewPromptHost> createState() => _ReviewPromptHostState();
}

class _ReviewPromptHostState extends ConsumerState<ReviewPromptHost> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    reviewPromptDue.addListener(_schedule);
    _schedule();
  }

  @override
  void didUpdateWidget(ReviewPromptHost old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _schedule();
  }

  @override
  void dispose() {
    reviewPromptDue.removeListener(_schedule);
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    if (!reviewPromptDue.value || !widget.active) return;
    _timer = Timer(_kDelay, _maybeShow);
  }

  Future<void> _maybeShow() async {
    final email = await reviewPromptEmail();
    if (!mounted) return;
    // Đã đánh giá ở máy khác → ghi nhận, không hỏi.
    final bool hasReview;
    try {
      hasReview = await ref.read(myReviewProvider.future) != null;
    } catch (_) {
      // Lỗi mạng: bỏ cache lỗi để lần lưu sau thử lại.
      if (mounted) ref.invalidate(myReviewProvider);
      return;
    }
    if (!mounted || !widget.active || await reviewPromptEmail() != email) return;
    if (hasReview) {
      unawaited(markReviewed(email));
      return;
    }
    if (!await isReviewPromptEligible()) return;
    if (!mounted || !widget.active) return;
    await showReviewSheet(context, mode: ReviewSheetMode.prompt);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
