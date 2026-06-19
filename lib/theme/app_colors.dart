import 'package:flutter/material.dart';

abstract final class AppColors {
  // Brand
  static const primary = Color(0xFF4F46E5);
  static const primaryLight = Color(0xFFEEF2FF);
  static const primaryDark = Color(0xFF3730A3);
  static const secondary = Color(0xFF7C3AED);

  // Gradient
  static const gradientBegin = Color(0xFF4F46E5);
  static const gradientEnd = Color(0xFF7C3AED);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientBegin, gradientEnd],
  );

  // Semantic
  static const success = Color(0xFF10B981);
  static const successLight = Color(0xFFD1FAE5);
  static const error = Color(0xFFEF4444);
  static const errorLight = Color(0xFFFEE2E2);
  static const warning = Color(0xFFF59E0B);
  static const warningLight = Color(0xFFFEF3C7);

  // Neutrals
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textHint = Color(0xFF9CA3AF);
  static const border = Color(0xFFE5E7EB);
  static const divider = Color(0xFFF3F4F6);
  static const surface = Color(0xFFF9FAFB);
  static const background = Color(0xFFFFFFFF);

  // Overlay
  static const overlay = Color(0x80000000);
}
