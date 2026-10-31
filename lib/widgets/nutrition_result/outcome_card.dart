
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'result_style.dart';

const _kPhotoTips = [
  'Chụp gần, món ăn chiếm phần lớn khung hình',
  'Đủ sáng, tránh ngược sáng và bóng che',
  'Chụp chếch từ trên xuống để thấy rõ cả đĩa',
];


// ─── Kết quả không thành (không thấy món / lỗi) ───────────────────────────────

enum OutcomeTone { warn, error }

class OutcomeAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const OutcomeAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
}

/// Lý do + mẹo chụp + hành động tiếp theo.
class OutcomeCard extends StatelessWidget {
  final OutcomeTone tone;
  final IconData icon;
  final String title;
  final String message;
  final String? aiSaw;
  final bool showTips;
  final OutcomeAction primary;
  final OutcomeAction secondary;

  const OutcomeCard({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    required this.message,
    this.aiSaw,
    this.showTips = false,
    required this.primary,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final (fg, gradient) = switch (tone) {
      OutcomeTone.warn => (
          AppColors.amber700,
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.amber200, AppColors.warning],
          ),
        ),
      OutcomeTone.error => (
          AppColors.errorInk,
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.red300, AppColors.error],
          ),
        ),
    };

    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, gradient: gradient),
                  child: Icon(icon, size: 24, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: ResultStyle.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.5,
                          color: ResultStyle.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (aiSaw != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: Colors.white,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(color: fg, child: const SizedBox(width: 3)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(9, 10, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI THẤY TRONG ẢNH',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: fg,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                aiSaw!,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: AppColors.plumBody,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (showTips) ...[
            const SizedBox(height: 14),
            Text(
              'MẸO CHỤP ĐỂ AI NHẬN RA MÓN',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: ResultStyle.muted,
              ),
            ),
            const SizedBox(height: 8),
            for (final tip in _kPhotoTips)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.check_circle_rounded,
                          size: 17, color: AppColors.violet500),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.4,
                          color: AppColors.plumBody,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          NeuButton(
            onPressed: primary.onPressed,
            tone: NeuTones.violetPink,
            height: 50,
            child: ResultButtonLabel(primary.label, icon: primary.icon),
          ),
          const SizedBox(height: 10),
          NeuButton(
            onPressed: secondary.onPressed,
            tone: NeuTones.secondaryButton,
            height: 48,
            depth: NeuDepth.m,
            child: ResultButtonLabel(
              secondary.label,
              icon: secondary.icon,
              iconColor: ResultStyle.accentPurple,
            ),
          ),
        ],
      ),
    );
  }
}

