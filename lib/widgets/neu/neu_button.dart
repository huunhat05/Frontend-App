import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/neu_tokens.dart';
import 'clay_button_surface.dart';

/// Nút claymorphism: NGHỈ = thân phồng nằm trên gờ đậm; NHẤN = thân lún
/// xuống phủ gờ. Tone CTA tím/error được vẽ thành nút đặc chữ trắng
/// (xem [ClayPalette.fromTone]) để nổi rõ trên nền neu nhạt.
class NeuButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final NeuTone tone;
  final double height;
  final double? width;
  final double depth;
  final double? radius;
  final bool loading;
  final Color? spinnerColor;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;

  const NeuButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.tone = NeuTones.authPurple,
    this.height = 54,
    this.width = double.infinity,
    this.depth = NeuDepth.l,
    this.radius,
    this.loading = false,
    this.spinnerColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.semanticLabel,
  });

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _press,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeIn,
  );

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _down() => _press.forward();
  void _up() => _press.reverse();

  @override
  void didUpdateWidget(NeuButton old) {
    super.didUpdateWidget(old);
    if (!_enabled && _press.value > 0) _press.reverse();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    final palette =
        disabled ? ClayPalette.disabled : ClayPalette.fromTone(widget.tone);
    final r = widget.radius ?? widget.height / 2;

    Widget label = widget.loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: palette.filled
                  ? palette.foreground
                  : widget.spinnerColor ?? palette.foreground,
            ),
          )
        : widget.child;
    label = clayForeground(palette, label);

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _down() : null,
        onTapUp: _enabled ? (_) => _up() : null,
        onTapCancel: _enabled ? _up : null,
        onTap: _enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: ClayButtonSurface(
          palette: palette,
          radius: r,
          ledge: clayLedge(widget.depth),
          width: widget.width,
          height: widget.height,
          elevated: !disabled,
          press: _curve,
          child: Padding(
            padding: widget.padding,
            child: Center(child: label),
          ),
        ),
      ),
    );
  }
}

/// Nút đặc ([ClayPalette.filled]): ép mọi chữ/icon con sang màu foreground
/// (trắng trên tím/đỏ, xám khi disabled) — call site cũ đặt màu cứng (tím
/// đậm) sẽ chìm trên nền đặc. Nút sáng giữ nguyên màu con (vd logo Google).
Widget clayForeground(ClayPalette palette, Widget child) {
  final themed = IconTheme.merge(
    data: IconThemeData(color: palette.foreground),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: palette.foreground),
      child: child,
    ),
  );
  if (!palette.filled) return themed;
  return ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) =>
        LinearGradient(colors: [palette.foreground, palette.foreground])
            .createShader(bounds),
    child: themed,
  );
}
