
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../utils/picked_image.dart';
import '../neu/neu.dart';
import 'result_style.dart';

// ─── Màn xác nhận ảnh ─────────────────────────────────────────────────────────

/// Header màn xác nhận ảnh: nút lùi (44px) + tiêu đề + phụ đề.
class PhotoReviewHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onBack;

  const PhotoReviewHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        NeuIconButton(
          icon: Icons.arrow_back_rounded,
          size: 44,
          iconSize: 22,
          iconColor: ResultStyle.ink,
          tooltip: 'Quay lại',
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.baloo2(
                  fontSize: 20,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: ResultStyle.ink,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PhotoHeroBadge {
  final String text;
  final IconData icon;
  final Color color;
  final Color bg;

  const PhotoHeroBadge({
    required this.text,
    required this.icon,
    required this.color,
    required this.bg,
  });
}

/// Ảnh lớn có viền gradient; khi phân tích: phủ mờ + vệt quét sáng chạy dọc.
class PhotoHero extends StatelessWidget {
  final String path;
  final bool analyzing;
  final PhotoHeroBadge? badge;

  const PhotoHero({
    super.key,
    required this.path,
    required this.analyzing,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 11,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          gradient: ResultStyle.cardGradient,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: AppColors.whiteA90,
              offset: Offset(-6, -6),
              blurRadius: 14,
            ),
            BoxShadow(
              color: AppColors.secondaryA18,
              offset: Offset(8, 10),
              blurRadius: 22,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: AppColors.lavenderFill),
              Semantics(
                image: true,
                label: 'Ảnh món ăn',
                child: pickedImage(path, fit: BoxFit.cover),
              ),
              if (badge != null)
                Positioned(left: 12, top: 12, child: _buildBadge(badge!)),
              if (analyzing) const _ScanOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(PhotoHeroBadge b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: b.bg,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: AppColors.blackA12,
            offset: Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(b.icon, size: 15, color: b.color),
          const SizedBox(width: 5),
          Text(
            b.text,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: b.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lớp phủ khi AI đang phân tích: phủ mờ, vệt quét sáng chạy từ trên xuống
/// (1.8s + nghỉ 0.2s, lặp) và nhãn "AI đang phân tích". Giảm chuyển động →
/// bỏ vệt quét, chỉ còn lớp phủ + nhãn tĩnh.
class _ScanOverlay extends StatefulWidget {
  const _ScanOverlay();

  @override
  State<_ScanOverlay> createState() => _ScanOverlayState();
}

class _ScanOverlayState extends State<_ScanOverlay>
    with SingleTickerProviderStateMixin {
  static const _bandFraction = 0.38;

  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.plumInkA28),
        if (!reduceMotion)
          ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, c) {
                final bandH = c.maxHeight * _bandFraction;
                return AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    // 90% đầu chu kỳ quét xuống (easeInOut), 10% cuối nghỉ.
                    final p = Curves.easeInOut
                        .transform((_ctrl.value / 0.9).clamp(0.0, 1.0));
                    final top = -bandH + p * (c.maxHeight + bandH);
                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: top,
                          height: bandH,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [AppColors.violet400A00, AppColors.violet300A50],
                              ),
                              border: Border(
                                bottom: BorderSide(
                                  color: AppColors.whiteA95,
                                  width: 2,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.violet300A90,
                                  offset: Offset(0, 10),
                                  blurRadius: 18,
                                  spreadRadius: -6,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.whiteA92,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!reduceMotion) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gradientEnd,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      'AI đang phân tích',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ResultStyle.accentPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thanh hành động cố định ở đáy màn xác nhận ảnh: Chụp lại + Phân tích.
class PhotoReviewActionBar extends StatelessWidget {
  final VoidCallback onAnalyze;
  final VoidCallback onRetake;

  const PhotoReviewActionBar({super.key, required this.onAnalyze, required this.onRetake});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.whiteA0, AppColors.whiteA94, Colors.white],
          stops: [0, 0.3, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: NeuButton(
                      onPressed: onRetake,
                      tone: NeuTones.secondaryButton,
                      height: 52,
                      child: const ResultButtonLabel(
                        'Chụp lại',
                        icon: Icons.photo_camera_rounded,
                        iconColor: ResultStyle.accentPurple,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: NeuButton(
                      onPressed: onAnalyze,
                      tone: NeuTones.violetPink,
                      height: 52,
                      child: const ResultButtonLabel(
                        'Phân tích',
                        icon: Icons.auto_awesome_rounded,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

