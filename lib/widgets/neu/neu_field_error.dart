import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Bảng màu thông báo lỗi dưới ô nhập (tông hồng-đỏ dịu, hợp nền tím nhạt).
abstract final class NeuErrorColors {
  static const text = AppColors.fieldErrorText;
  static const fillTop = AppColors.fieldErrorFillTop;
  static const fillBottom = AppColors.fieldErrorFillBottom;
  static const stroke = AppColors.rose600A20;
  static const badge = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.fieldErrorBadgeStart, AppColors.rose600],
  );
}

/// Thông báo lỗi dạng bong bóng có đuôi chỉ lên ô nhập: huy hiệu "!" tròn
/// gradient + chữ. Xuất hiện bằng trượt xuống + mờ dần, huy hiệu bật nảy;
/// biến mất thì thu gọn mượt (không giật layout).
class NeuFieldError extends StatelessWidget {
  final String? message;

  /// Lấy font từ style của màn (cỡ/màu/độ đậm do widget quyết định).
  final TextStyle? style;

  /// Khoảng cách từ mép trái tới đuôi bong bóng (canh theo chữ trong ô).
  final double tailX;

  const NeuFieldError({
    super.key,
    required this.message,
    this.style,
    this.tailX = 22,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final msg = message;
    return AnimatedSize(
      duration: Duration(milliseconds: reduce ? 0 : 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topLeft,
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: reduce ? 0 : 260),
        reverseDuration: Duration(milliseconds: reduce ? 0 : 140),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topLeft,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, -0.25),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        child: msg == null
            ? const SizedBox(width: double.infinity, height: 0)
            : _Bubble(
                key: ValueKey(msg),
                message: msg,
                style: style,
                tailX: tailX,
                animate: !reduce,
              ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String message;
  final TextStyle? style;
  final double tailX;
  final bool animate;

  const _Bubble({
    super.key,
    required this.message,
    required this.style,
    required this.tailX,
    required this.animate,
  });

  static const _tail = 6.0;

  @override
  Widget build(BuildContext context) {
    final text = (style ?? const TextStyle()).copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: NeuErrorColors.text,
      height: 1.25,
      letterSpacing: 0,
    );
    return Semantics(
      liveRegion: true,
      label: message,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 4, left: 6, right: 6),
        child: Align(
          alignment: Alignment.topLeft,
          child: CustomPaint(
            painter: _BubblePainter(tailX: tailX - 6, tail: _tail),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6 + _tail, 12, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Badge(animate: animate),
                  const SizedBox(width: 8),
                  Flexible(child: Text(message, style: text)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Huy hiệu "!" tròn gradient, bật nảy nhẹ khi xuất hiện.
class _Badge extends StatelessWidget {
  final bool animate;

  const _Badge({required this.animate});

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: NeuErrorColors.badge,
        boxShadow: [
          BoxShadow(
            color: AppColors.rose600.withValues(alpha: 0.35),
            offset: const Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.priority_high_rounded,
        size: 14,
        color: Colors.white,
      ),
    );
    if (!animate) return badge;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.elasticOut,
      child: badge,
      builder: (context, t, child) => Transform.scale(
        scale: 0.4 + 0.6 * t,
        child: Transform.rotate(angle: (1 - t) * -0.6, child: child),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final double tailX;
  final double tail;

  const _BubblePainter({required this.tailX, required this.tail});

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTRB(0, tail, size.width, size.height);
    final r = math.min(12.0, body.height / 2);
    final tx = tailX
        .clamp(r + tail, math.max(r + tail, size.width - r - tail))
        .toDouble();
    // Hợp thân bo tròn + đuôi thành một đường liền để viền không cắt ngang đuôi.
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(r))),
      Path()
        ..moveTo(tx - tail, tail + 1)
        ..quadraticBezierTo(tx - 1.5, 1.5, tx, 0)
        ..quadraticBezierTo(tx + 1.5, 1.5, tx + tail, tail + 1)
        ..close(),
    );

    canvas.drawShadow(path, AppColors.rose600A25, 3, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [NeuErrorColors.fillTop, NeuErrorColors.fillBottom],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = NeuErrorColors.stroke,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tailX != tailX || old.tail != tail;
}

/// Rung ngang ô nhập một lần mỗi khi xuất hiện lỗi mới (đổi nội dung lỗi).
/// Tắt khi người dùng bật giảm chuyển động.
class NeuErrorShake extends StatefulWidget {
  final String? error;
  final Widget child;

  const NeuErrorShake({super.key, required this.error, required this.child});

  @override
  State<NeuErrorShake> createState() => _NeuErrorShakeState();
}

class _NeuErrorShakeState extends State<NeuErrorShake>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(NeuErrorShake old) {
    super.didUpdateWidget(old);
    final e = widget.error;
    if (e != null &&
        e != old.error &&
        !MediaQuery.disableAnimationsOf(context)) {
      _c.forward(from: 0);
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
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        // Sóng tắt dần: 3 nhịp, biên độ 7px → 0.
        final dx = math.sin(t * math.pi * 6) * 7 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}
