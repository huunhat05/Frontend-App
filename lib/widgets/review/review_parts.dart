import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'review_style.dart';

class ReviewHeader extends StatelessWidget {
  final bool done;
  final String title;
  final String subtitle;

  const ReviewHeader({
    super.key,
    required this.done,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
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
                  color: kReviewInk,
                  height: 1.25,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12, color: kReviewMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Chip lựa chọn nhanh (điều thích / chưa ổn).
class ReviewChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const ReviewChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = label;
    final on = selected;
    return NeuChip(
      selected: on,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      onTap: onTap,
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
}

/// 5 sao dạng radio group: chạm hoặc kéo ngang để chọn. Nhãn cao cố định →
/// không giật bố cục. Mỗi sao có vùng chạm 52px.
class ReviewStarPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final bool loading;

  const ReviewStarPicker({
    super.key,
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
                value > 0 ? kReviewRatingLabel[value] : 'Chạm vào sao để chấm điểm',
                style: GoogleFonts.baloo2(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: kReviewRatingColor[value],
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
      label: '$v sao – ${kReviewRatingLabel[v]}',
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
                color: on ? kReviewStarOn : kReviewStarOff,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReviewThanks extends StatelessWidget {
  final int rating;
  final VoidCallback onClose;

  const ReviewThanks({super.key, required this.rating, required this.onClose});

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
                        color: v <= rating ? kReviewStarOn : kReviewStarOff,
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
                  fontSize: 14, height: 1.5, color: kReviewMuted),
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
