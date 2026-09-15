import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/neu_tokens.dart';
import 'neu_surface.dart';

/// Nút neumorphism: NGHỈ = raised (bóng 2 chiều ngoài khối); NHẤN = chuyển
/// sang inset (bóng đổi chỗ, nằm trong khối) — hiệu ứng đặc trưng của
/// neumorphism, khác với "lún" (scale/translate) của claymorphism.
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
    final tone = disabled ? NeuTones.disabled : widget.tone;
    final r = widget.radius ?? widget.height / 2;

    Widget label = widget.loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: widget.spinnerColor ?? tone.onColor,
            ),
          )
        : widget.child;
    if (disabled && !widget.loading) {
      label = Opacity(opacity: 0.7, child: label);
    }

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
        child: AnimatedBuilder(
          animation: _curve,
          builder: (context, child) => NeuSurface(
            tone: tone,
            radius: r,
            depth: widget.depth,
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
      ),
    );
  }
}
