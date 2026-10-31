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
import 'review_images.dart';

// Sheet "Đánh giá Snaf": 5 sao → (tuỳ số sao) chọn nhanh điều thích / chưa ổn
// + ô góp ý + ảnh đính kèm → gửi PUT /reviews/me. Mỗi tài khoản 1 đánh giá,
// gửi lại là sửa.
//
//   showReviewSheet(context, mode: ReviewSheetMode.profile)  mở từ Hồ sơ (điền sẵn đánh giá cũ)
//   showReviewSheet(context, mode: ReviewSheetMode.prompt)   tự mời sau khoảnh khắc tích cực (có "Để sau")

const _kInk = AppColors.ink;
const _kMuted = AppColors.textSecondary;
const _kSubtle = AppColors.lavenderHint;
const _kStarOn = AppColors.warning;
const _kStarOff = AppColors.starOff;
const _kMaxComment = 1000;

const _kRatingLabel = ['', 'Rất tệ', 'Chưa tốt', 'Tạm ổn', 'Tốt', 'Tuyệt vời!'];
const _kRatingColor = [
  AppColors.lavenderHint,
  AppColors.errorInk,
  AppColors.orange700,
  AppColors.yellow700,
  AppColors.green700,
  AppColors.green700,
];

const _kLikes = [
  'AI nhận diện chuẩn',
  'Dễ dùng',
  'Giao diện đẹp',
  'AI Coach hữu ích',
  'Theo dõi tiện',
];
const _kIssues = [
  'AI nhận diện sai món',
  'Calo chưa chính xác',
  'App chậm',
  'Khó dùng',
  'Thiếu món Việt',
  'Giá Pro cao',
];

const _kSep = ' — ';

/// Ghép lựa chọn nhanh + góp ý thành 1 comment (backend chỉ có 1 trường).
String _joinComment(List<String> tags, String text) {
  final joined = [
    tags.join(', '),
    text.trim(),
  ].where((s) => s.isNotEmpty).join(_kSep);
  return joined.length > _kMaxComment
      ? joined.substring(0, _kMaxComment)
      : joined;
}

/// Tách ngược comment cũ → lựa chọn nhanh (nếu khớp danh sách) + phần góp ý còn lại.
({List<String> tags, String text}) _splitComment(String? comment) {
  if (comment == null || comment.isEmpty) return (tags: const [], text: '');
  final i = comment.indexOf(_kSep);
  final head = i >= 0 ? comment.substring(0, i) : comment;
  final parts = head.split(', ');
  const known = {..._kLikes, ..._kIssues};
  if (!parts.every(known.contains)) return (tags: const [], text: comment);
  return (
    tags: parts,
    text: i >= 0 ? comment.substring(i + _kSep.length) : '',
  );
}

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
    final prev = _splitComment(review?.comment);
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
      final prev = _splitComment(r?.comment);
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
    final text = _joinComment(_tags, _commentCtrl.text);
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
    final tagsPrefix = _tags.isEmpty ? 0 : _tags.join(', ').length + _kSep.length;
    final commentMax = _kMaxComment - tagsPrefix;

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
                          _buildHeader(done != null, title, subtitle),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                        child: done != null
                            ? _Thanks(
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

  Widget _buildHeader(bool done, String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: done
                  ? const [AppColors.emerald400, AppColors.emerald600]
                  : const [AppColors.amber400, AppColors.orange500],
            ),
          ),
          child: Icon(
            done ? Icons.check_rounded : Icons.rate_review_rounded,
            size: 21,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.baloo2(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _kInk,
                  height: 1.25,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildForm(int commentMax) {
    final options = _positive ? _kLikes : _kIssues;
    final commentLen = _commentCtrl.text.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StarPicker(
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
                          color: _kInk),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      container: true,
                      label: 'Chọn nhanh',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in options) _buildChip(t),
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
                            color: _kMuted),
                        children: [
                          TextSpan(
                            text: '(không bắt buộc)',
                            style: GoogleFonts.inter(
                                fontWeight: FontWeight.w500, color: _kSubtle),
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
                                  fontSize: 14, height: 1.4, color: _kInk),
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
                                    : _kSubtle,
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

  Widget _buildChip(String t) {
    final on = _tags.contains(t);
    return NeuChip(
      selected: on,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      onTap: () => _toggleTag(t),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            on ? Icons.check_rounded : Icons.add_rounded,
            size: 14,
            color: on ? AppColors.violetInk : AppColors.lavenderMuted,
          ),
          const SizedBox(width: 4),
          Text(
            t,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: on ? AppColors.violetDusk : AppColors.plumText,
            ),
          ),
        ],
      ),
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
                    foregroundColor: _kMuted,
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

/// 5 sao dạng radio group: chạm hoặc kéo ngang để chọn. Nhãn cao cố định →
/// không giật bố cục. Mỗi sao có vùng chạm 52px.
class _StarPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final bool loading;

  const _StarPicker({
    required this.value,
    required this.onChanged,
    required this.loading,
  });

  static const _cell = 52.0;
  static const _gap = 6.0;

  void _dragTo(double dx) {
    final v = (dx / (_cell + _gap)).floor() + 1;
    onChanged(v.clamp(1, 5));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Column(
        children: [
          Semantics(
            container: true,
            label: 'Số sao',
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: loading ? 0.5 : 1,
              child: GestureDetector(
                onHorizontalDragStart: (d) => _dragTo(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => _dragTo(d.localPosition.dx),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var v = 1; v <= 5; v++) ...[
                      if (v > 1) const SizedBox(width: _gap),
                      _buildStar(v),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 24,
            child: Semantics(
              liveRegion: true,
              child: Text(
                value > 0 ? _kRatingLabel[value] : 'Chạm vào sao để chấm điểm',
                style: GoogleFonts.baloo2(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _kRatingColor[value],
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStar(int v) {
    final on = v <= value;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: v == value,
      label: '$v sao – ${_kRatingLabel[v]}',
      onTap: () => onChanged(v),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(v),
        child: SizedBox(
          width: _cell,
          height: _cell,
          child: Center(
            child: AnimatedScale(
              scale: on ? 1 : 0.9,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Icon(
                on ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 44,
                color: on ? _kStarOn : _kStarOff,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Thanks extends StatelessWidget {
  final int rating;
  final VoidCallback onClose;

  const _Thanks({required this.rating, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
      child: Column(
        children: [
          Semantics(
            label: '$rating sao',
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var v = 1; v <= 5; v++)
                  Padding(
                    padding: EdgeInsets.only(left: v > 1 ? 4 : 0),
                    // Sao bật lên lần lượt, trễ dần theo thứ tự.
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: Duration(milliseconds: 250 + v * 50),
                      curve: Curves.easeOutBack,
                      builder: (_, s, child) => Opacity(
                        opacity: ((s - 0.4) / 0.6).clamp(0.0, 1.0),
                        child: Transform.scale(scale: s, child: child),
                      ),
                      child: Icon(
                        v <= rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 30,
                        color: v <= rating ? _kStarOn : _kStarOff,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              rating >= 4
                  ? 'Đánh giá của bạn tiếp thêm động lực cho đội Snaf. Chúc bạn ăn ngon, sống khoẻ!'
                  : 'Bọn mình sẽ đọc kỹ góp ý của bạn để cải thiện Snaf. Bạn có thể sửa đánh giá trong Hồ sơ bất cứ lúc nào.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 14, height: 1.5, color: _kMuted),
            ),
          ),
          const SizedBox(height: 20),
          NeuButton(
            onPressed: onClose,
            tone: NeuTones.violetPink,
            height: 52,
            child: Text(
              'Đóng',
              style: GoogleFonts.baloo2(
                  fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
