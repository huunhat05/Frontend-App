import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

// Static TextStyle cache cho các phần neu (heading/nút/chip = Baloo 2).
abstract final class StatsText {
  static final header = GoogleFonts.baloo2(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );
  // Chữ trên nền neu tím nhạt dùng onColor (tím đậm) — chữ trắng gần như
  // không đọc được trên nền pastel.
  static final toggleOn = GoogleFonts.baloo2(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: NeuTones.violet.onColor,
  );
  static final toggleOff = GoogleFonts.baloo2(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textHint,
  );
  static final button = GoogleFonts.baloo2(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: NeuTones.violetPink.onColor,
  );
}

/// 72.0 → "72", 72.5 → "72.5".
String statsFmtNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// 1.280 → "1.280" (dấu chấm ngăn nghìn kiểu VN).
String statsFmtThousands(double v) {
  final digits = v.round().abs().toString();
  final buf = StringBuffer(v.round() < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}
