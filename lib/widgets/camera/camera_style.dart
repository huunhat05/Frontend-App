import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

// ─── Màu pastel cục bộ cho mockup sáng ───────────────────────────────────────

abstract final class CameraStyle {
  static const _pastelStart = AppColors.violet400; // tím nhạt
  static const _pastelMid   = AppColors.indigo400; // tím-xanh
  static const _pastelEnd   = AppColors.fuchsia300; // hồng nhạt

  static const pastelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_pastelStart, _pastelMid, _pastelEnd],
  );
}

// ─── Text styles (nền sáng) ───────────────────────────────────────────────────

abstract final class CameraText {
  static final title = GoogleFonts.inter(
    color: AppColors.ink,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static final placeholder = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 14,
  );
  static final placeholderDenied = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 13,
    height: 1.5,
  );
  static final settingsButton = GoogleFonts.inter(
    color: Colors.white,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
}
