import 'package:flutter/material.dart';

import '../../theme/neu_tokens.dart';
import 'clay_button_surface.dart';
import 'neu_button.dart' show clayForeground;
import 'neu_field_error.dart';
import 'neu_surface.dart';
import 'neu_text_field.dart';

/// Nút icon tròn clay: thân tròn trên gờ, lún xuống khi nhấn.
class NeuIconButton extends StatefulWidget {
  final IconData? icon;
  final Widget? child;
  final VoidCallback? onPressed;
  final NeuTone tone;
  final double size;
  final double depth;
  final Color iconColor;
  final double? iconSize;
  final String? tooltip;

  const NeuIconButton({
    super.key,
    this.icon,
    this.child,
    required this.onPressed,
    this.tone = NeuTones.mainWhite,
    this.size = 44,
    this.depth = NeuDepth.m,
    this.iconColor = Colors.black87,
    this.iconSize,
    this.tooltip,
  }) : assert(icon != null || child != null);

  @override
  State<NeuIconButton> createState() => _NeuIconButtonState();
}

class _NeuIconButtonState extends State<NeuIconButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 180),
  );

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final s = widget.size;
    final palette = enabled
        ? ClayPalette.fromTone(widget.tone)
        : ClayPalette.disabled;
    final ledge = clayLedge(widget.depth);
    final content = widget.child ??
        Icon(
          widget.icon,
          size: widget.iconSize ?? (s * 0.45).clamp(18, 30).toDouble(),
          color: widget.iconColor,
        );

    Widget result = Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _press.forward() : null,
        onTapUp: enabled ? (_) => _press.reverse() : null,
        onTapCancel: enabled ? _press.reverse : null,
        onTap: widget.onPressed,
        child: ClayButtonSurface(
          palette: palette,
          // Thân tròn: cao = s, gờ thêm phía dưới.
          radius: s / 2,
          ledge: ledge,
          width: s,
          height: s + ledge,
          elevated: enabled,
          press: _press,
          child: Center(child: clayForeground(palette, content)),
        ),
      ),
    );
    if (widget.tooltip != null) {
      result = Tooltip(message: widget.tooltip!, child: result);
    }
    return result;
  }
}

/// Chip: chưa chọn = PHẲNG (nền + viền mảnh), đang chọn = nổi neu màu violet.
/// Nhờ vậy trong một hàng chip chỉ cái đang chọn có bóng.
class NeuChip extends StatefulWidget {
  final Widget child;
  final bool selected;
  final VoidCallback? onTap;
  final NeuTone tone;
  final NeuTone selectedTone;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;

  const NeuChip({
    super.key,
    required this.child,
    this.selected = false,
    this.onTap,
    this.tone = NeuTones.dayChip,
    this.selectedTone = NeuTones.violet,
    this.radius = NeuRadius.tag,
    this.depth = NeuDepth.s,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.width,
    this.height,
  });

  @override
  State<NeuChip> createState() => _NeuChipState();
}

class _NeuChipState extends State<NeuChip> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final tappable = widget.onTap != null;
    final tone = widget.selected ? widget.selectedTone : widget.tone;
    final body = NeuSurface(
      tone: tone,
      radius: widget.radius,
      depth: widget.depth,
      width: widget.width,
      height: widget.height,
      inset: _down && tappable,
      flat: !widget.selected,
      child: Padding(
        padding: widget.padding,
        child: Align(alignment: Alignment.center, child: widget.child),
      ),
    );
    return tappable
        ? Semantics(
            button: true,
            selected: widget.selected,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _set(true),
              onTapUp: (_) => _set(false),
              onTapCancel: () => _set(false),
              onTap: widget.onTap,
              child: body,
            ),
          )
        : body;
  }
}

/// Segmented control neu: rãnh lõm (inset) + thumb phồng (raised) trượt.
class NeuSegmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? errorText;
  final NeuTone thumbTone;
  final TextStyle selectedStyle;
  final TextStyle unselectedStyle;
  final TextStyle? errorStyle;
  final double height;
  final bool main;

  const NeuSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.selectedStyle,
    required this.unselectedStyle,
    this.errorText,
    this.errorStyle,
    this.thumbTone = NeuTones.authPurple,
    this.height = 54,
    this.main = false,
  });

  @override
  Widget build(BuildContext context) {
    final n = options.length;
    final idx = options.indexWhere((o) => o.$1 == value);
    final hasError = errorText != null;
    const pad = 5.0;
    final inner = height - pad * 2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeuErrorShake(
          error: errorText,
          child: NeuInsetShell(
            height: height,
            hasError: hasError,
            main: main,
            padding: const EdgeInsets.all(pad),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: idx < 0 ? 0 : 1,
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutBack,
                      alignment: Alignment(
                        n <= 1 ? 0 : -1 + 2 * (idx < 0 ? 0 : idx) / (n - 1),
                        -1,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / n,
                        child: NeuSurface(
                          tone: thumbTone,
                          radius: inner / 2,
                          depth: NeuDepth.s,
                          height: inner,
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < n; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == idx,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onChanged(options[i].$1),
                            child: SizedBox(
                              height: inner,
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 150),
                                  style: i == idx
                                      ? selectedStyle
                                      : unselectedStyle,
                                  child: Text(
                                    options[i].$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        NeuFieldError(message: errorText, style: errorStyle),
      ],
    );
  }
}
