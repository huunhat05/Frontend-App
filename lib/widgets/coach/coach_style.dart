import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Màu dùng chung cho màn AI Coach.
abstract final class CoachStyle {
  static const ink = AppColors.ink;
  static const muted = AppColors.textSecondary;

  /// Nền vùng chat — tím rất nhạt để thẻ trả lời trắng của AI nổi lên.
  static const bg = AppColors.coachBackground;
  static const line = AppColors.lavenderLine;
  static const violet = AppColors.violet;
  static const violetInk = AppColors.violetInk;
  static const error = AppColors.errorInk;

  /// Cùng gradient với nút clay tím ([ClayPalette.violet]) — bong bóng người
  /// dùng và avatar AI cùng một màu thương hiệu.
  static const violetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.violetBright, AppColors.violet],
  );
}
