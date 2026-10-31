import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

// ─── Mức calo của 1 ngày so với mục tiêu ──────────────────────────────────────

enum MonthDayLevel {
  under('Thiếu', AppColors.warning),
  onTarget('Đạt', AppColors.success),
  over('Vượt', AppColors.rose500),

  /// Có ghi nhưng hồ sơ chưa có mục tiêu để so.
  logged('Đã ghi', AppColors.violet400);

  final String label;
  final Color color;
  const MonthDayLevel(this.label, this.color);

  /// Đạt = trong khoảng 85%–110% mục tiêu calo.
  static MonthDayLevel of(double calories, double? target) {
    if (target == null || target <= 0) return logged;
    final ratio = calories / target;
    if (ratio < 0.85) return under;
    if (ratio > 1.10) return over;
    return onTarget;
  }
}

const kMonthInk = AppColors.ink;
const kMonthMuted = AppColors.textSecondary;
const kMonthFaint = AppColors.textHint;
const kMonthViolet = AppColors.gradientEnd;

String monthFmt0(double v) => v.round().toString();
String monthFmt1(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

abstract final class MonthText {
  static final month = GoogleFonts.baloo2(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: kMonthInk,
  );
  static final weekday = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: kMonthFaint,
  );
  static final cardTitle = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textSubtle,
  );
  static final statValue = GoogleFonts.baloo2(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: kMonthInk,
    height: 1.1,
  );
  static final statUnit = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: kMonthFaint,
  );
  static final statLabel = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: kMonthMuted,
  );
  static final body = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: kMonthMuted,
    height: 1.4,
  );
  static final bodyStrong = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: kMonthInk,
  );
  static final legend = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: kMonthMuted,
  );
}

