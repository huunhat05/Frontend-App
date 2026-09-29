import 'package:flutter/material.dart';

/// Breakpoint chiều rộng dùng chung cho layout web/desktop.
///
/// mobile  : < 600
/// tablet  : 600 – 1023
/// desktop : >= 1024
///
/// Mobile giữ nguyên UI hiện tại; tablet/desktop chỉ là phần bổ sung.
enum ScreenSize { mobile, tablet, desktop }

abstract final class Breakpoints {
  static const double tablet = 600;
  static const double desktop = 1024;

  static ScreenSize of(double width) {
    if (width >= desktop) return ScreenSize.desktop;
    if (width >= tablet) return ScreenSize.tablet;
    return ScreenSize.mobile;
  }
}

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  ScreenSize get screenSize => Breakpoints.of(screenWidth);
  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;

  /// true khi >= 600 (tablet + desktop) — dùng để chuyển sang layout rộng.
  bool get isWide => screenWidth >= Breakpoints.tablet;
}

/// Constraint cho bottom sheet: trên màn rộng thu hẹp và căn giữa sheet
/// (trông như panel nổi); mobile trả về null → giữ nguyên hành vi mặc định.
BoxConstraints? sheetConstraints(BuildContext context) =>
    context.isWide ? const BoxConstraints(maxWidth: 560) : null;

/// Chiều rộng VÙNG NỘI DUNG (sau khi trừ sidebar) từ đó các màn chuyển sang
/// layout nhiều cột. Screens đo bằng LayoutBuilder chứ không dùng MediaQuery.
const double kWideContentWidth = 760;
