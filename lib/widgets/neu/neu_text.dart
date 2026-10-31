import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

/// Static TextStyle cache cho các màn main (heading / nút / chip = Baloo 2
/// w700; body giữ Inter). Static final → GoogleFonts chỉ resolve 1 lần.
abstract final class NeuText {
  static const _ink = AppColors.textPrimary;

  static final heading26 = GoogleFonts.baloo2(
    fontSize: 26, fontWeight: FontWeight.w700, color: _ink, height: 1.2,
  );
  static final heading18 = GoogleFonts.baloo2(
    fontSize: 18, fontWeight: FontWeight.w700, color: _ink, height: 1.25,
  );
  static final button16White = GoogleFonts.baloo2(
    fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white,
  );
  static final button16Ink = GoogleFonts.baloo2(
    fontSize: 16, fontWeight: FontWeight.w700, color: _ink,
  );
  static final chip12White = GoogleFonts.baloo2(
    fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1,
  );
  static final chip12Ink = GoogleFonts.baloo2(
    fontSize: 12, fontWeight: FontWeight.w700, color: _ink, height: 1.1,
  );
}
