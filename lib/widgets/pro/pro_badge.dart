import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

/// Màu nhấn riêng của Pro: tím thương hiệu → hổ phách. Chỉ dùng cho điểm nhấn
/// nhỏ (badge, icon hero, viền gói được chọn) — khối lớn vẫn là nền neu.
abstract final class ProColors {
  static const violet = AppColors.gradientEnd;
  static const amber = AppColors.warning;
  static const ink = AppColors.plumInk;
  static const muted = AppColors.plumMuted;
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.violet500, AppColors.pink500, amber],
    stops: [0, .55, 1],
  );
  static const softBg = AppColors.proSoftBg;
}

/// Nhãn "PRO" nhỏ cạnh tên/tiêu đề.
class ProBadge extends StatelessWidget {
  final double fontSize;
  final String label;

  const ProBadge({super.key, this.fontSize = 11, this.label = 'PRO'});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * .7, vertical: fontSize * .22),
      decoration: BoxDecoration(
        gradient: ProColors.gradient,
        borderRadius: BorderRadius.circular(fontSize),
        boxShadow: const [
          BoxShadow(color: AppColors.purple500A20, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: fontSize + 1, color: Colors.white),
          SizedBox(width: fontSize * .3),
          Text(
            label,
            style: GoogleFonts.baloo2(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
              letterSpacing: .6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ô icon gradient Pro (hero của paywall / trang Pro).
class ProIconTile extends StatelessWidget {
  final IconData icon;
  final double size;

  const ProIconTile({super.key, this.icon = Icons.auto_awesome_rounded, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: ProColors.gradient,
        borderRadius: BorderRadius.circular(size * .32),
        boxShadow: const [
          BoxShadow(color: AppColors.purple500A25, blurRadius: 20, offset: Offset(0, 8)),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * .48),
    );
  }
}
