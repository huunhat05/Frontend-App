import 'package:flutter/material.dart';

/// Rải các ngôi sao 4 cánh (motif trong logo) ở vị trí cố định theo tỉ lệ.
class SparkleField extends StatelessWidget {
  final Color color;
  final double opacity;

  const SparkleField({super.key, required this.color, this.opacity = 1});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _SparklePainter(color.withValues(alpha: opacity)),
        size: Size.infinite,
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  final Color color;
  _SparklePainter(this.color);

  // (x, y theo tỉ lệ, bán kính px)
  static const _stars = [
    (0.08, 0.10, 9.0),
    (0.86, 0.08, 12.0),
    (0.93, 0.22, 6.0),
    (0.14, 0.34, 6.0),
    (0.80, 0.40, 8.0),
    (0.05, 0.62, 10.0),
    (0.45, 0.05, 5.0),
    (0.62, 0.92, 7.0),
    (0.28, 0.88, 5.0),
    (0.95, 0.75, 9.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (x, y, r) in _stars) {
      canvas.drawPath(
          sparklePath(Offset(x * size.width, y * size.height), r), paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}

/// Ngôi sao 4 cánh lõm giống logo.
Path sparklePath(Offset c, double r) {
  final w = r * 0.22;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + w * 0.4, c.dy - w * 0.4, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + w * 0.4, c.dy + w * 0.4, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - w * 0.4, c.dy + w * 0.4, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - w * 0.4, c.dy - w * 0.4, c.dx, c.dy - r)
    ..close();
}
