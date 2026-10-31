import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/entitlements.dart';
import '../../theme/app_colors.dart';
import 'pro_badge.dart';

/// Thanh "đã dùng x/y lượt hôm nay" (trang Pro, hồ sơ).
class QuotaMeter extends StatelessWidget {
  final IconData icon;
  final String label;
  final Quota quota;

  const QuotaMeter({super.key, required this.icon, required this.label, required this.quota});

  @override
  Widget build(BuildContext context) {
    final ratio = quota.limit == 0 ? 0.0 : quota.used / quota.limit;
    final full = quota.exhausted;
    final barColor = full ? AppColors.red600 : ProColors.violet;
    return Semantics(
      label: '$label: đã dùng ${quota.used} trên ${quota.limit} lượt hôm nay',
      child: Row(
        children: [
          Icon(icon, size: 18, color: ProColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label,
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w500, color: ProColors.ink)),
                    ),
                    Text(
                      '${quota.used}/${quota.limit}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: full ? AppColors.errorInk : ProColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: AppColors.softDivider,
                      valueColor: AlwaysStoppedAnimation(barColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
