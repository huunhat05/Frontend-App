import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/app_review.dart';
import '../../providers/review_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/review_prompt.dart';
import '../app_toast.dart';
import '../neu/neu.dart';

import 'review_comment.dart';
import 'review_images.dart';
import 'review_parts.dart';
import 'review_style.dart';

// Sheet "Đánh giá Snaf": 5 sao → (tuỳ số sao) chọn nhanh điều thích / chưa ổn
// + ô góp ý + ảnh đính kèm → gửi PUT /reviews/me. Mỗi tài khoản 1 đánh giá,
// gửi lại là sửa.
//
//   showReviewSheet(context, mode: ReviewSheetMode.profile)  mở từ Hồ sơ (điền sẵn đánh giá cũ)
//   showReviewSheet(context, mode: ReviewSheetMode.prompt)   tự mời sau khoảnh khắc tích cực (có "Để sau")


enum ReviewSheetMode { profile, prompt }

/// Đang mở sheet đánh giá — chặn mở chồng khi bấm nhanh hoặc prompt tự mở
/// đúng lúc user bấm từ Hồ sơ.
bool _reviewSheetOpen = false;

/// Mở bottom sheet đánh giá. [ReviewSheetMode.prompt] ghi nhận "đã mời" ngay
/// (hoãn 30 ngày dù user bấm "Để sau" hay vuốt đóng).
Future<void> showReviewSheet(
  BuildContext context, {
  ReviewSheetMode mode = ReviewSheetMode.profile,
}) async {
  if (_reviewSheetOpen) return;
  _reviewSheetOpen = true;
  if (mode == ReviewSheetMode.prompt) unawaited(markPrompted());
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReviewSheet(mode: mode, toastContext: context),
    );
  } finally {
    _reviewSheetOpen = false;
  }
}

class ReviewSheet extends ConsumerStatefulWidget {
  final ReviewSheetMode mode;
  /// Context của màn mở sheet (Hồ sơ / host mời đánh giá): nằm dưới root
  /// Overlay và sống lâu hơn sheet → toast vẫn hiện khi sheet đã đóng.
  /// (Context của root Navigator thì KHÔNG — Overlay nằm bên dưới nó.)
  final BuildContext toastContext;

  const ReviewSheet({super.key, required this.mode, required this.toastContext});

  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  late final TextEditingController _commentCtrl;
  late final ReviewAttachments _attach;

  /// Context của root Navigator — còn sống sau khi sheet đóng, dùng để hiện
  /// toast nếu gửi xong khi user đã vuốt đóng sheet.
  late final BuildContext _toastContext;

  /// null = đang tải đánh giá cũ (khoá nút gửi).
  bool _loadingExisting = false;
  AppReview? _existing;
  int _rating = 0;
  List<String> _tags = [];
  bool _sending = false;
  int? _done;

  /// Người dùng đã chạm sao/chip/gõ/đổi ảnh trước khi đánh giá cũ tải xong →
  /// không đè lên.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _toastContext = widget.toastContext;
    // Đánh giá cũ: lấy từ cache nếu Hồ sơ đã tải, không thì gọi API.
    final cached = ref.read(myReviewProvider);
    final review = cached.valueOrNull;
    final prev = splitReviewComment(review?.comment);
    _existing = review;
    _rating = review?.rating ?? 0;
    _tags = [...prev.tags];
    _commentCtrl = TextEditingController(text: prev.text)
      ..addListener(() => setState(() {}));
    _attach = ReviewAttachments(
      repository: ref.read(reviewRepositoryProvider),
      onError: (m) => AppToast.error(_toastContext, m),
      onInfo: (m) =>
          AppToast.info(_toastContext, m, icon: Icons.photo_library_rounded),
      initial: review?.images ?? const [],
    );
    if (!cached.hasValue) {
      _loadingExisting = true;
      _loadExisting(cached.hasError);
    }
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _attach.dispose();
    super.dispose();
  }

  Future<void> _loadExisting(bool retry) async {
    if (retry) ref.invalidate(myReviewProvider);
    final email = await reviewPromptEmail();
    try {
      final r = await ref.read(myReviewProvider.future);
      if (!mounted) return;
      final prefill = r != null && !_touched;
      final prev = splitReviewComment(r?.comment);
      // Gán text ngoài setState: controller có listener gọi setState.
      if (prefill) _commentCtrl.text = prev.text;
      setState(() {
        _existing = r;
        _loadingExisting = false;
        if (prefill) {
          _rating = r.rating;
          _tags = [...prev.tags];
        }
      });
      if (r != null) {
        unawaited(markReviewed(email));
        if (!_touched) _attach.reset(r.images);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingExisting = false);
    }
  }

  bool get _positive => _rating >= 4;

  void _pickRating(int v) {
    if (v == _rating) return;
    HapticFeedback.selectionClick();
    setState(() {
      _touched = true;
      // Đổi nhóm tích cực ↔ tiêu cực thì bỏ các lựa chọn nhanh của nhóm cũ.
      if ((v >= 4) != (_rating >= 4)) _tags = [];
      _rating = v;
    });
  }

  void _toggleTag(String t) {
    setState(() {
      _touched = true;
      _tags = _tags.contains(t)
          ? _tags.where((x) => x != t).toList()
          : [..._tags, t];
    });
  }

  Future<void> _submit() async {
    if (_rating == 0 || _sending || _loadingExisting || _attach.uploading) {
      return;
    }
    setState(() => _sending = true);
    final rating = _rating;
    final text = joinReviewComment(_tags, _commentCtrl.text);
    final keys = _attach.keys;
    // Chốt trước await: sheet có thể bị đóng giữa chừng (ref không dùng được nữa).
    final repo = ref.read(reviewRepositoryProvider);
    final cache = ref.read(myReviewProvider.notifier);
    final email = await reviewPromptEmail();
    try {
      final r = await repo.submit(
        rating: rating,
        comment: text,
        imageKeys: keys,
      );
      // Đã đăng xuất / đổi tài khoản trong lúc gửi → không ghi cache, cờ của người khác.
      if (await reviewPromptEmail() != email) return;
      cache.set(r ??
          AppReview(
            rating: rating,
            comment: text.isEmpty ? null : text,
            images: [for (final k in keys) ReviewImage(key: k)],
          ));
      unawaited(markReviewed(email));
      if (mounted) {
        setState(() => _done = rating);
      } else {
        // ignore: use_build_context_synchronously -- root navigator context, còn sống sau khi sheet đóng
        AppToast.success(_toastContext, AppMessages.reviewThanks);
      }
    } on ApiException catch (e) {
      // ignore: use_build_context_synchronously
      AppToast.error(_toastContext, e.friendlyMessage);
    } catch (_) {
      // ignore: use_build_context_synchronously
      AppToast.error(_toastContext, AppMessages.genericError);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final done = _done;
    final editing = _existing != null;
    final title = done != null
        ? 'Cảm ơn bạn!'
        : editing
            ? 'Đánh giá của bạn'
            : 'Bạn thấy Snaf thế nào?';
    final subtitle = done != null
        ? 'Đánh giá đã được gửi'
        : editing
            ? 'Bạn đã chấm ${_existing!.rating}★ · sửa bất cứ lúc nào'
            : 'Chưa tới 10 giây — giúp Snaf tốt hơn mỗi ngày';
    // Chừa chỗ cho phần lựa chọn nhanh ghép phía trước — tổng không vượt 1000.
    final tagsPrefix = _tags.isEmpty ? 0 : _tags.join(', ').length + kReviewSep.length;
    final commentMax = kReviewMaxComment - tagsPrefix;

    // Bàn phím mở → sheet co lại theo phần còn trống, không bị đẩy ra ngoài.
    final maxHeight = math.min(
      mq.size.height * 0.88,
      mq.size.height - mq.viewInsets.bottom - mq.padding.top - 8,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Stack(
            children: [
              const Positioned.fill(child: ColoredBox(color: Colors.white)),
              // Vệt kem ấm ở đầu sheet, tan dần về trắng sau 150px.
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 150,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.reviewGradientTop, Colors.white],
                    ),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: AppColors.sandBorder,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          ReviewHeader(
                            done: done != null,
                            title: title,
                            subtitle: subtitle,
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                        child: done != null
                            ? ReviewThanks(
                                rating: done,
                                onClose: () => Navigator.of(context).pop(),
                              )
                            : _buildForm(commentMax),
                      ),
                    ),
                    if (done == null) _buildFooter(editing),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(int commentMax) {
    final options = _positive ? kReviewLikes : kReviewIssues;
    final commentLen = _commentCtrl.text.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReviewStarPicker(
          value: _rating,
          onChanged: _pickRating,
          loading: _loadingExisting,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _rating == 0
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(
                      _positive ? 'Bạn thích điều gì nhất?' : 'Điều gì chưa ổn?',
                      style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: kReviewInk),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      container: true,
                      label: 'Chọn nhanh',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in options)
                            ReviewChip(
                              label: t,
                              selected: _tags.contains(t),
                              onTap: () => _toggleTag(t),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text.rich(
                      TextSpan(
                        text: 'Góp ý thêm ',
                        style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: kReviewMuted),
                        children: [
                          TextSpan(
                            text: '(không bắt buộc)',
                            style: GoogleFonts.inter(
                                fontWeight: FontWeight.w500, color: kReviewSubtle),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Stack(
                      children: [
                        NeuInsetShell(
                          main: true,
                          height: 112,
                          radius: 18,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 26),
                          child: Semantics(
                            label: 'Góp ý thêm',
                            child: TextField(
                              controller: _commentCtrl,
                              onChanged: (_) => _touched = true,
                              expands: true,
                              maxLines: null,
                              minLines: null,
                              maxLength: commentMax,
                              textAlignVertical: TextAlignVertical.top,
                              textCapitalization: TextCapitalization.sentences,
                              cursorColor: NeuColors.focusMain,
                              style: GoogleFonts.inter(
                                  fontSize: 14, height: 1.4, color: kReviewInk),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                counterText: '',
                                hintText: _positive
                                    ? 'Điều gì giúp bạn duy trì thói quen ăn uống?'
                                    : 'Kể bọn mình nghe chuyện gì đã xảy ra để sửa nhanh nhất…',
                                hintStyle: GoogleFonts.inter(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: AppColors.lavenderFaint),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 14,
                          bottom: 9,
                          child: IgnorePointer(
                            child: Text(
                              '$commentLen/$commentMax',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: commentLen >= commentMax
                                    ? AppColors.errorInk
                                    : kReviewSubtle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    AttachmentGrid(
                      controller: _attach,
                      hint: _positive
                          ? 'Ảnh chỉ đội Snaf xem, không công khai.'
                          : 'Ảnh chụp màn hình lỗi giúp bọn mình sửa nhanh hơn. Chỉ đội Snaf xem, không công khai.',
                      onTouched: () => _touched = true,
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildFooter(bool editing) {
    return ListenableBuilder(
      listenable: _attach,
      builder: (context, _) {
        final uploading = _attach.uploading;
        final canSubmit = _rating > 0 && !_loadingExisting && !uploading;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            children: [
              NeuButton(
                onPressed: canSubmit ? _submit : null,
                loading: _sending,
                tone: NeuTones.violetPink,
                height: 52,
                child: Text(
                  uploading
                      ? 'Đang tải ảnh lên…'
                      : editing
                          ? 'Cập nhật đánh giá'
                          : 'Gửi đánh giá',
                  style: GoogleFonts.baloo2(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (_attach.failed > 0 && !uploading)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${_attach.failed} ảnh chưa tải lên được — bấm “Thử lại” trên ảnh hoặc xoá đi, ảnh lỗi sẽ không được gửi.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppColors.errorInk),
                  ),
                ),
              if (widget.mode == ReviewSheetMode.prompt && !editing)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: kReviewMuted,
                  ),
                  child: Text(
                    'Để sau',
                    style: GoogleFonts.inter(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
