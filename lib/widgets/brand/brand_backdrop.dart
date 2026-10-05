import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout/mouse_parallax.dart';
import 'particle_field.dart';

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

/// Một vệt sáng tròn mờ dần (radial gradient) — rẻ hơn BackdropFilter blur.
class GlowBlob extends StatelessWidget {
  final double size;
  final Color color;

  const GlowBlob({super.key, required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// Nền trang trí cho layout rộng: gradient pastel + các vệt sáng tông logo +
/// lưới chấm mảnh + sao 4 cánh.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final s = math.max(c.maxWidth, c.maxHeight);
      return Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF6F1FC),
                  Color(0xFFEFE6FA),
                  Color(0xFFE4E8FD)
                ],
              ),
            ),
          ),
          // Các lớp dịch theo chuột (MouseParallax ở AuthFrame); lưới chấm
          // và sao được vẽ tràn ra ngoài để khi dịch không lộ mép trống.
          const Positioned(
            left: -_gridInset,
            top: -_gridInset,
            right: -_gridInset,
            bottom: -_gridInset,
            child: ParallaxLayer(
              depth: _gridDepth,
              child: IgnorePointer(
                child: CustomPaint(painter: _DotGridPainter()),
              ),
            ),
          ),
          // Các chấm quanh con trỏ phồng lên, đậm màu và dạt ra xa chuột.
          const Positioned.fill(child: _CursorDots()),
          Positioned(
            left: -s * 0.18,
            top: -s * 0.20,
            child: ParallaxLayer(
              depth: 36,
              child: GlowBlob(size: s * 0.55, color: const Color(0x55B57BE6)),
            ),
          ),
          Positioned(
            right: -s * 0.12,
            bottom: -s * 0.22,
            child: ParallaxLayer(
              depth: -30,
              child: GlowBlob(size: s * 0.60, color: const Color(0x55A9BCFB)),
            ),
          ),
          Positioned(
            left: c.maxWidth * 0.30,
            bottom: -s * 0.18,
            child: ParallaxLayer(
              depth: 22,
              child: GlowBlob(size: s * 0.38, color: const Color(0x33F0A6CA)),
            ),
          ),
          const Positioned(
            left: -40,
            top: -40,
            right: -40,
            bottom: -40,
            child: ParallaxLayer(
              depth: -18,
              child: SparkleField(color: Color(0xFFA957D7), opacity: 0.22),
            ),
          ),
          // Hạt lơ lửng trôi chậm, mỗi hạt một độ sâu parallax.
          const Positioned.fill(child: ParticleField()),
        ],
      );
    });
  }
}

// Lưới chấm nền: khoảng cách, phần vẽ tràn ra mỗi phía, độ sâu parallax.
const double _gridGap = 28;
const double _gridInset = 24;
const double _gridDepth = -8;

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const gap = _gridGap;
    final paint = Paint()..color = const Color(0x147C3AED);
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter old) => false;
}

/// Lớp phủ chỉ vẽ các chấm trong bán kính quanh con trỏ (~100 chấm) mỗi frame,
/// trùng vị trí với lưới nền (kể cả độ dịch parallax), nên không phải vẽ lại cả
/// lưới khi chuột di chuyển.
class _CursorDots extends StatelessWidget {
  const _CursorDots();

  @override
  Widget build(BuildContext context) {
    final controller = ParallaxController.of(context);
    if (controller == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _CursorDotsPainter(controller)),
      ),
    );
  }
}

class _CursorDotsPainter extends CustomPainter {
  final ParallaxController c;

  _CursorDotsPainter(this.c) : super(repaint: c);

  static const _radius = 150.0;
  static const _push = 10.0;
  static const _violet = Color(0xFF9B4FD3);
  static const _blue = Color(0xFF6F86F2);

  @override
  void paint(Canvas canvas, Size size) {
    final p = c.pointer;
    final presence = c.presence;
    if (p == null || presence < 0.01) return;

    // Quầng sáng mờ dưới con trỏ.
    final glowRect = Rect.fromCircle(center: p, radius: _radius);
    canvas.drawCircle(
      p,
      _radius,
      Paint()
        ..shader = RadialGradient(colors: [
          _violet.withValues(alpha: 0.10 * presence),
          _violet.withValues(alpha: 0),
        ]).createShader(glowRect),
    );

    // Gốc lưới trong toạ độ màn: lùi phần tràn + độ dịch parallax hiện tại.
    final origin =
        const Offset(-_gridInset + _gridGap / 2, -_gridInset + _gridGap / 2) +
            c.offset * _gridDepth;
    final i0 = ((p.dx - _radius - origin.dx) / _gridGap).floor();
    final i1 = ((p.dx + _radius - origin.dx) / _gridGap).ceil();
    final j0 = ((p.dy - _radius - origin.dy) / _gridGap).floor();
    final j1 = ((p.dy + _radius - origin.dy) / _gridGap).ceil();

    final paint = Paint();
    for (var j = j0; j <= j1; j++) {
      for (var i = i0; i <= i1; i++) {
        final base = origin + Offset(i * _gridGap, j * _gridGap);
        final delta = base - p;
        final d = delta.distance;
        if (d >= _radius) continue;
        final t = 1 - d / _radius;
        final e = t * t * (3 - 2 * t); // smoothstep
        final pos = d > 0.01 ? base + delta / d * (_push * e) : base;
        final hue = ((delta.dx / _radius) + 1) / 2;
        paint.color = Color.lerp(_violet, _blue, hue)!
            .withValues(alpha: 0.75 * e * presence);
        canvas.drawCircle(pos, 1.1 + 2.4 * e, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CursorDotsPainter old) => old.c != c;
}
