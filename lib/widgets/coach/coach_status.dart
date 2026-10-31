import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'coach_style.dart';

/// Thay ô nhập khi đã hết lượt hỏi hôm nay.
class CoachLimitCard extends StatelessWidget {
  final bool isPro;
  final VoidCallback onUpgrade;
  const CoachLimitCard({super.key, required this.isPro, required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: CoachStyle.line),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.coachErrorBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.hourglass_bottom_rounded, size: 20, color: CoachStyle.error),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Đã hết lượt hỏi hôm nay',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.w700, color: CoachStyle.ink)),
                  const SizedBox(height: 2),
                  Text(
                    isPro ? 'Lượt hỏi sẽ được làm mới vào ngày mai.' : 'Nâng cấp Pro để hỏi thêm ngay.',
                    style: GoogleFonts.inter(fontSize: 12.5, color: CoachStyle.muted),
                  ),
                ],
              ),
            ),
            if (!isPro) ...[
              const SizedBox(width: 10),
              NeuButton(
                onPressed: onUpgrade,
                tone: NeuTones.violet,
                width: 104,
                height: 44,
                depth: NeuDepth.m,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('Nâng cấp', style: NeuText.button16Ink.copyWith(fontSize: 15)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CoachErrorBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const CoachErrorBody({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.textHint),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: GoogleFonts.inter(color: CoachStyle.muted, fontSize: 14)),
            const SizedBox(height: 16),
            NeuButton(
              onPressed: onRetry,
              tone: NeuTones.violetPink,
              width: 160,
              height: 46,
              child: Text('Thử lại', style: NeuText.button16Ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Đầu lịch sử chat khi gói Free không xem được tin cũ hơn.
class CoachHistoryLockedBanner extends StatelessWidget {
  final VoidCallback onUpgrade;

  const CoachHistoryLockedBanner({super.key, required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Material(
          color: AppColors.coachChipBg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onUpgrade,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_clock_rounded, size: 16, color: CoachStyle.violet),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: 'Tin nhắn cũ hơn đã được ẩn. ',
                            style: GoogleFonts.inter(fontSize: 13, color: CoachStyle.muted),
                          ),
                          TextSpan(
                            text: 'Xem với Pro',
                            style: GoogleFonts.inter(
                                fontSize: 13, fontWeight: FontWeight.w700, color: CoachStyle.violet),
                          ),
                        ]),
                      ),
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
