import 'package:flutter/material.dart';

/// Màu dùng chung cho màn AI Coach.
abstract final class CoachStyle {
  static const ink = Color(0xFF1F2937);
  static const muted = Color(0xFF6B7280);

  /// Nền vùng chat — tím rất nhạt để thẻ trả lời trắng của AI nổi lên.
  static const bg = Color(0xFFF7F5FB);
  static const line = Color(0xFFE6E0F0);
  static const violet = Color(0xFF6233C4);
  static const violetInk = Color(0xFF5826A8);
  static const error = Color(0xFFB91C1C);

  /// Cùng gradient với nút clay tím ([ClayPalette.violet]) — bong bóng người
  /// dùng và avatar AI cùng một màu thương hiệu.
  static const violetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8257E0), Color(0xFF6233C4)],
  );
}
