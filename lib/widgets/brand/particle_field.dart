import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../layout/mouse_parallax.dart';

/// Các hạt tròn lơ lửng trôi chậm trên nền: mỗi hạt có độ sâu riêng nên dịch
/// theo chuột (parallax) khác nhau và né nhẹ khi con trỏ đi qua.
///
/// Vị trí tính trực tiếp từ thời gian (không lưu state từng frame); cả đám vẽ
/// trong một CustomPaint có RepaintBoundary riêng nên mỗi frame rất rẻ.
/// Ticker tự dừng khi tab ẩn (TickerMode); tắt chuyển động khi người dùng bật
/// giảm chuyển động.
class ParticleField extends StatefulWidget {
  const ParticleField({super.key});

  @override
  State<ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<ParticleField>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  Ticker? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      _ticker ??= createTicker((d) => _time.value = d.inMicroseconds / 1e6)
        ..start();
    } else {
      _ticker?.stop();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ParallaxController.of(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(builder: (context, c) {
          final particles = _Particle.generate(c.biggest);
          return CustomPaint(
            size: c.biggest,
            painter: _ParticlePainter(
              particles: particles,
              time: _time,
              parallax: controller,
            ),
          );
        }),
      ),
    );
  }
}

class _Particle {
  final Offset base;
  final Offset velocity; // px/giây
  final double radius;
  final double depth; // px dịch tối đa theo chuột
  final double alpha;
  final double phase;
  final Color color;

  const _Particle(this.base, this.velocity, this.radius, this.depth, this.alpha,
      this.phase, this.color);

  static const _palette = [
    Color(0xFFA957D7),
    Color(0xFF8C8EF0),
    Color(0xFFB98AF0),
    Color(0xFFF0A6CA),
  ];

  static final _cache = <Size, List<_Particle>>{};

  /// Seed cố định → bố cục ổn định giữa các lần build; mật độ theo diện tích.
  static List<_Particle> generate(Size size) {
    if (size.isEmpty) return const [];
    final key = Size(size.width.roundToDouble(), size.height.roundToDouble());
    return _cache.putIfAbsent(key, () {
      if (_cache.length > 8) _cache.clear();
      final rnd = math.Random(7);
      final count = (size.width * size.height / 19000).clamp(28, 64).round();
      return List.generate(count, (_) {
        final r = 1.4 + math.pow(rnd.nextDouble(), 2.2) * 4.6;
        final angle = rnd.nextDouble() * math.pi * 2;
        final speed = 5 + rnd.nextDouble() * 12;
        return _Particle(
          Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
          Offset(math.cos(angle), math.sin(angle) * 0.6 - 0.4) * speed,
          r,
          8 + r * 9, // hạt to = gần → dịch nhiều
          0.28 + rnd.nextDouble() * 0.32,
          rnd.nextDouble() * math.pi * 2,
          _palette[rnd.nextInt(_palette.length)],
        );
      });
    });
  }
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final ValueNotifier<double> time;
  final ParallaxController? parallax;

  _ParticlePainter({
    required this.particles,
    required this.time,
    required this.parallax,
  }) : super(repaint: Listenable.merge([time, if (parallax != null) parallax]));

  static const _margin = 40.0;
  static const _repelRadius = 130.0;
  static const _repelPush = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final offset = parallax?.offset ?? Offset.zero;
    final pointer = parallax?.pointer;
    final presence = parallax?.presence ?? 0;
    final w = size.width + _margin * 2;
    final h = size.height + _margin * 2;
    final paint = Paint();

    for (final p in particles) {
      // Trôi + lắc nhẹ, quấn vòng qua mép (có lề để không "bật" ra đột ngột).
      final sway = Offset(
          math.sin(t * 0.6 + p.phase) * 6, math.cos(t * 0.45 + p.phase) * 4);
      var x = (p.base.dx + p.velocity.dx * t + _margin) % w - _margin;
      var y = (p.base.dy + p.velocity.dy * t + _margin) % h - _margin;
      var pos = Offset(x, y) + sway + offset * p.depth;

      if (pointer != null && presence > 0.01) {
        final d = pos - pointer;
        final dist = d.distance;
        if (dist < _repelRadius && dist > 0.01) {
          final k = 1 - dist / _repelRadius;
          pos += d / dist * (_repelPush * k * k * presence);
        }
      }

      final twinkle = 0.75 + 0.25 * math.sin(t * 1.3 + p.phase * 3);
      final a = p.alpha * twinkle;
      if (p.radius > 3) {
        // Quầng mờ cho hạt to thay cho blur (rẻ hơn MaskFilter trên web).
        paint.color = p.color.withValues(alpha: a * 0.25);
        canvas.drawCircle(pos, p.radius * 2.2, paint);
      }
      paint.color = p.color.withValues(alpha: a);
      canvas.drawCircle(pos, p.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) =>
      old.particles != particles ||
      old.time != time ||
      old.parallax != parallax;
}

/// Cho [child] nhấp nhô nhẹ lên xuống liên tục như đang bay lơ lửng.
class IdleFloat extends StatefulWidget {
  final Widget child;
  final double amplitude;
  final Duration period;

  /// 0 → 1: lệch nhịp để các phần tử không nhấp nhô cùng lúc.
  final double phase;

  const IdleFloat({
    super.key,
    required this.child,
    this.amplitude = 6,
    this.period = const Duration(milliseconds: 4200),
    this.phase = 0,
  });

  @override
  State<IdleFloat> createState() => _IdleFloatState();
}

class _IdleFloatState extends State<IdleFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.value = widget.phase;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, math.sin(_c.value * math.pi * 2) * widget.amplitude),
        child: child,
      ),
    );
  }
}
