import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/neu_tokens.dart';
import 'neu_surface.dart';

/// Bảng màu một nút clay: thân gradient trên→dưới, gờ (ledge) đậm hơn nằm
/// dưới thân tạo khối 3D "đất nặn", và màu chữ/icon.
///
/// [filled] = nút đặc (nền đậm, chữ trắng) → NeuButton ép mọi chữ/icon con
/// sang [foreground] để luôn đủ tương phản dù call site đặt màu cứng.
@immutable
class ClayPalette {
  final Color top;
  final Color bottom;
  final Color ledge;
  final Color foreground;
  final Color? border;
  final bool filled;

  const ClayPalette({
    required this.top,
    required this.bottom,
    required this.ledge,
    required this.foreground,
    this.border,
    this.filled = false,
  });

  /// CTA chính — tím thương hiệu đặc, chữ trắng (tương phản ≈ 8:1).
  static const violet = ClayPalette(
    top: AppColors.violetBright,
    bottom: AppColors.violet,
    ledge: AppColors.clayVioletLedge,
    foreground: Colors.white,
    filled: true,
  );

  /// Hành động nguy hiểm (xoá, đăng xuất) — đỏ đặc, chữ trắng (≈ 5:1).
  static const danger = ClayPalette(
    top: AppColors.clayDangerTop,
    bottom: AppColors.clayDangerBottom,
    ledge: AppColors.clayDangerLedge,
    foreground: Colors.white,
    filled: true,
  );

  static const success = ClayPalette(
    top: AppColors.claySuccessTop,
    bottom: AppColors.successInk,
    ledge: AppColors.claySuccessLedge,
    foreground: Colors.white,
    filled: true,
  );

  static const disabled = ClayPalette(
    top: AppColors.clayDisabledTop,
    bottom: AppColors.clayDisabledBottom,
    ledge: AppColors.clayDisabledLedge,
    foreground: AppColors.disabledInk,
    border: AppColors.clayDisabledBorder,
    filled: true,
  );

  /// Nút phụ: thân sáng gần trắng, viền + gờ cùng sắc với [tone].
  factory ClayPalette.light(NeuTone tone) {
    final hsl = HSLColor.fromColor(tone.base);
    Color l(double v) => hsl.withLightness(v.clamp(0.0, 1.0)).toColor();
    return ClayPalette(
      top: Colors.white,
      bottom: l(hsl.lightness.clamp(0.0, .95) + .02),
      ledge: hsl
          .withSaturation((hsl.saturation + .1).clamp(0.0, 1.0))
          .withLightness((hsl.lightness - .2).clamp(0.0, 1.0))
          .toColor(),
      foreground: tone.onColor,
      border: l(hsl.lightness - .1),
    );
  }

  /// Ánh xạ tone neu cũ sang nút clay: các tone CTA tím → [violet] đặc,
  /// error → [danger], success → [success], còn lại → nút sáng.
  factory ClayPalette.fromTone(NeuTone tone) {
    if (identical(tone, NeuTones.disabled)) return disabled;
    if (identical(tone, NeuTones.authPurple) ||
        identical(tone, NeuTones.welcomeCta) ||
        identical(tone, NeuTones.onboardingCta) ||
        identical(tone, NeuTones.violetPink) ||
        identical(tone, NeuTones.violet) ||
        identical(tone, NeuTones.primary)) {
      return violet;
    }
    if (identical(tone, NeuTones.error)) return danger;
    if (identical(tone, NeuTones.success)) return success;
    return ClayPalette.light(tone);
  }
}

/// Độ dày gờ clay theo depth neu cũ (l=6 → 4px, m=4 → 3px, s=3 → 2px).
double clayLedge(double depth) => (depth * .67).clamp(2.0, 5.0).roundToDouble();

/// Vẽ khối nút clay. NGHỈ: thân nằm trên gờ, bóng đổ mềm cùng sắc.
/// NHẤN (`press` → 1): thân lún xuống phủ gần hết gờ, bóng thu lại.
class ClayButtonPainter extends CustomPainter {
  final ClayPalette palette;
  final double radius;
  final double ledge;
  final Animation<double>? press;
  final bool elevated;

  ClayButtonPainter({
    required this.palette,
    required this.radius,
    required this.ledge,
    this.press,
    this.elevated = true,
  }) : super(repaint: press);

  static Paint _blur(Color c, double blur) => Paint()
    ..color = c
    ..maskFilter =
        MaskFilter.blur(BlurStyle.normal, Shadow.convertRadiusToSigma(blur));

  @override
  void paint(Canvas canvas, Size size) {
    final t = (press?.value ?? 0.0).clamp(0.0, 1.0);
    final p = palette;
    final bodyH = size.height - ledge;
    final r = radius.clamp(0.0, bodyH / 2);
    final sink = ledge * .75 * t;

    final ledgeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, ledge, size.width, bodyH),
      Radius.circular(r),
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, sink, size.width, bodyH),
      Radius.circular(r),
    );

    // Bóng đổ mềm nhuộm màu gờ — nhỏ lại khi nhấn.
    if (elevated) {
      final k = 1 - .65 * t;
      canvas.drawRRect(
        ledgeRect.shift(Offset(0, 5 * k)).deflate(3),
        _blur(p.ledge.withValues(alpha: (p.filled ? .38 : .28) * k), 12),
      );
    }

    // Gờ dưới thân.
    canvas.drawRRect(ledgeRect, Paint()..color = p.ledge);

    // Thân gradient.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.top, p.bottom],
        ).createShader(body.outerRect),
    );

    // Viền sáng phía trên + bóng tối nhẹ đáy thân (khối phồng như đất nặn).
    canvas.save();
    canvas.clipRRect(body);
    NeuSurfacePainter.paintInset(
      canvas,
      body,
      Colors.white.withValues(alpha: p.filled ? .32 : .9),
      const Offset(0, 2.5),
      3,
    );
    NeuSurfacePainter.paintInset(
      canvas,
      body,
      p.ledge.withValues(alpha: p.filled ? .30 : .14),
      const Offset(0, -2.5),
      4,
    );
    canvas.restore();

    if (p.border != null) {
      canvas.drawRRect(
        body.deflate(.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = p.border!,
      );
    }
  }

  @override
  bool shouldRepaint(ClayButtonPainter old) =>
      old.palette != palette ||
      old.radius != radius ||
      old.ledge != ledge ||
      old.press != press ||
      old.elevated != elevated;
}

/// Khối clay dùng chung cho NeuButton / NeuIconButton. [child] được đặt trên
/// phần thân và lún xuống cùng thân khi nhấn.
class ClayButtonSurface extends StatelessWidget {
  final ClayPalette palette;
  final double radius;
  final double ledge;
  final Animation<double> press;
  final bool elevated;
  final double? width;
  final double? height;
  final Widget child;

  const ClayButtonSurface({
    super.key,
    required this.palette,
    required this.radius,
    required this.ledge,
    required this.press,
    required this.child,
    this.elevated = true,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: ClayButtonPainter(
          palette: palette,
          radius: radius,
          ledge: ledge,
          press: press,
          elevated: elevated,
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: AnimatedBuilder(
            animation: press,
            builder: (context, child) => Padding(
              padding: EdgeInsets.only(
                top: ledge * .75 * press.value,
                bottom: ledge * (1 - .75 * press.value),
              ),
              child: child,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
