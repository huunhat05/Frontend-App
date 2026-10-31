import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'coach_style.dart';

class CoachAvatar extends StatelessWidget {
  final double size;
  const CoachAvatar({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: CoachStyle.violetGradient,
        border: Border.all(color: Colors.white, width: size >= 64 ? 4 : 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.violet.withValues(alpha: .28),
            blurRadius: size * .4,
            offset: Offset(0, size * .12),
          ),
        ],
      ),
      child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: size * .48),
    );
  }
}

class CoachTitle extends StatelessWidget {
  const CoachTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CoachAvatar(size: 40),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AI Coach', style: NeuText.heading18.copyWith(height: 1.1)),
              const SizedBox(height: 2),
              Text(
                'Trợ lý dinh dưỡng AI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 12.5, color: CoachStyle.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Số lượt hỏi còn lại hôm nay — bấm để mở paywall (gói Free).
class CoachQuotaPill extends StatelessWidget {
  final int remaining;
  final int limit;
  final VoidCallback? onTap;

  const CoachQuotaPill({super.key, required this.remaining, required this.limit, this.onTap});

  @override
  Widget build(BuildContext context) {
    final out = remaining <= 0;
    final low = remaining <= 2;
    final fg = out ? CoachStyle.error : (low ? AppColors.warningInk : CoachStyle.violetInk);
    final bg = out
        ? AppColors.coachErrorBg
        : (low ? AppColors.coachWarningBg : AppColors.coachChipBg);
    return Semantics(
      button: onTap != null,
      label: 'Còn $remaining trên $limit lượt hỏi hôm nay',
      child: Tooltip(
        message: 'Lượt hỏi AI Coach hôm nay',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 16, color: fg),
                    const SizedBox(width: 3),
                    Text(
                      '$remaining/$limit',
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
