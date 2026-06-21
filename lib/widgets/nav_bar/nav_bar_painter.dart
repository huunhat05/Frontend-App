import 'package:flutter/material.dart';

// ─── NavBar CustomPainter ─────────────────────────────────────────────────────
// Pill-shaped bar (rounded-rect) with an optional smooth cubic-bezier notch
// at `notchCenterX`. Fill is a horizontal gradient matching the Figma palette.

class NavBarPainter extends CustomPainter {
  final double notchCenterX;
  final bool showNotch;

  static const double _notchW = 60.0; // total width of notch opening
  static const double _notchD = 24.0; // depth of the notch from bar top
  static const double _radius = 20.0; // rounded-rect corner (not full pill)

  const NavBarPainter({required this.notchCenterX, required this.showNotch});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = _buildPath(w, h);

    // Soft shadow
    canvas.drawShadow(path, const Color(0x45000000), 10, false);

    // Gradient fill: pink → lavender → light blue
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFF8DAEC), // soft pink
          Color(0xFFF2ECF6), // light lavender
          Color(0xFFD8E7FB), // light blue
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, fillPaint);

    // Subtle violet glow around the FAB zone
    canvas.save();
    canvas.clipPath(path);
    final glowCenter = Offset(w * 0.60, h * 0.80);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF9CA8F2).withOpacity(0.45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: 65));
    canvas.drawCircle(glowCenter, 65, glowPaint);
    canvas.restore();
  }

  Path _buildPath(double w, double h) {
    final r = _radius; // rounded-rect corner

    if (!showNotch) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r)),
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
