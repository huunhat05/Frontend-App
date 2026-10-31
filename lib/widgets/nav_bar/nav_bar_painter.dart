import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

// ─── NavBar CustomPainter (neumorphism) ────────────────────────────────────
// Pill-shaped bar (rounded-rect) with an optional smooth cubic-bezier notch
// at `notchCenterX`. Fill is now a SINGLE flat base color (no multi-color
// gradient) — the bar "floats" above the page purely via 2 symmetric,
// same-hue shadows: light top-left, dark bottom-right.

class NavBarPainter extends CustomPainter {
  final double notchCenterX;
  final bool showNotch;

  static const double _notchW = 60.0; // total width of notch opening
  static const double _notchD = 24.0; // depth of the notch from bar top
  static const double _radius = 20.0; // rounded-rect corner (not full pill)

  /// Biên độ bóng (không còn là lớp đáy chiếm layout — chỉ là khoảng chừa
  /// cho bóng đổ tràn ra ngoài widget).
  static const double depth = 6.0;

  /// Nền phẳng — cùng tông với [NeuTones.mainWhite] để thanh nav "nổi" lên
  /// từ chính mặt phẳng nền, không lệch màu.
  static const _base = AppColors.neuBase;
  static const _light = AppColors.background;
  static const _dark = AppColors.navShadowDark;

  const NavBarPainter({required this.notchCenterX, required this.showNotch});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = _buildPath(w, h);

    // (1) Bóng sáng trên-trái + bóng tối dưới-phải — cùng sắc nền, mềm.
    canvas.drawPath(
      path.shift(const Offset(-depth, -depth)),
      Paint()
        ..color = _light.withValues(alpha: .8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      path.shift(const Offset(depth, depth)),
      Paint()
        ..color = _dark.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // (2) Thân phẳng — MÀU DUY NHẤT.
    canvas.drawPath(path, Paint()..color = _base);
  }

  Path _buildPath(double w, double h) {
    const r = _radius; // rounded-rect corner

    if (!showNotch) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(0, 0, w, h), const Radius.circular(r)),
        );
    }

    const shoulder = 14.0; // horizontal blend on each side of the notch

    // Keep the whole scoop (incl. its blend shoulders) inside the bar so it can
    // never overrun a rounded corner — the root cause of the old edge glitch.
    final nc = notchCenterX.clamp(_notchW / 2 + r, w - _notchW / 2 - r);
    final nL = nc - _notchW / 2;
    final nR = nc + _notchW / 2;

    // Where the flat top meets the notch blend — clamped to the straight edge.
    final leftBlend = (nL - shoulder).clamp(r, w - r);
    final rightBlend = (nR + shoulder).clamp(r, w - r);

    // top-left corner → flat top → notch scoop → flat top → top-right corner
    // → right edge → bottom → left edge → close.
    return Path()
      ..moveTo(r, 0)
      ..lineTo(leftBlend, 0)
      // left shoulder (cubic bezier — eases down into the scoop)
      ..cubicTo(nL + shoulder * 0.5, 0, nL + shoulder * 0.5, _notchD,
          nc - _notchW * 0.18, _notchD)
      // scoop bottom (slight S-curve at the base for softness)
      ..cubicTo(nc - 6, _notchD, nc + 6, _notchD, nc + _notchW * 0.18, _notchD)
      // right shoulder (eases back up to the flat top)
      ..cubicTo(nR - shoulder * 0.5, _notchD, nR - shoulder * 0.5, 0, rightBlend, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldRepaint(covariant NavBarPainter old) =>
      old.notchCenterX != notchCenterX || old.showNotch != showNotch;
}
