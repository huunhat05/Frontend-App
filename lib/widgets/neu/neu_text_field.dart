import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/neu_tokens.dart';
import 'neu_field_error.dart';
import 'neu_surface.dart';

/// Vỏ input neumorphism: LUÔN ở trạng thái inset (chìm) — 2 bóng cùng-sắc-nền
/// nằm trong khối, tối trên-trái / sáng dưới-phải. Focus → carve sâu hơn;
/// error → bóng ngả đỏ nhẹ (vẫn cùng nguyên tắc 2 bóng, không viền màu).
class NeuInsetShell extends StatelessWidget {
  final Widget child;

  /// null = co giãn theo nội dung (vd ô chat nhiều dòng) — khi đó nên truyền [radius].
  final double? height;
  final double? radius;
  final bool focused;
  final bool hasError;
  final bool main;
  final EdgeInsetsGeometry padding;
  final Color? fill;

  const NeuInsetShell({
    super.key,
    required this.child,
    this.height = 52,
    this.radius,
    this.focused = false,
    this.hasError = false,
    this.main = false,
    this.padding = EdgeInsets.zero,
    this.fill,
  });

  @override
  Widget build(BuildContext context) {
    final base =
        fill ?? (main ? NeuTones.mainWhite.base : NeuTones.authWhite.base);
    final depth = focused ? 6.0 : 4.5;
    NeuSurfaceStyle? style;
    if (hasError) {
      final p = NeuShadowPair.fromBase(base);
      style = NeuSurfaceStyle(
        base: base,
        light: p.light,
        dark: Color.lerp(p.dark, NeuColors.errorRing, .55)!,
      );
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: height,
      child: NeuSurface(
        tone: NeuTone(base: base),
        style: style,
        radius: radius ?? (height ?? 52) / 2,
        depth: depth,
        inset: true,
        height: height,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// InputDecoration trần cho TextField đặt trong [NeuInsetShell] — ghi đè MỌI viền/nền
/// của inputDecorationTheme (theme có filled + OutlineInputBorder), nếu không sẽ lộ
/// thêm 1 ô trắng có viền bên trong vỏ neu.
InputDecoration neuBareInputDecoration(
    {String? hintText, TextStyle? hintStyle, int? hintMaxLines}) {
  return InputDecoration(
    hintText: hintText,
    hintStyle: hintStyle,
    hintMaxLines: hintMaxLines,
    isCollapsed: true,
    filled: false,
    contentPadding: EdgeInsets.zero,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    disabledBorder: InputBorder.none,
  );
}

/// Text field neu inset. Là [FormField] để error text nằm NGOÀI khối.
class NeuTextField extends StatefulWidget {
  final String hint;
  final TextEditingController? controller;
  final bool obscureText;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextStyle? style;
  final TextStyle? hintStyle;
  final TextStyle? errorStyle;
  final double height;
  final bool main;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextAlign textAlign;
  final bool enabled;
  final double horizontalPadding;

  const NeuTextField({
    super.key,
    required this.hint,
    this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.prefixIcon,
    this.validator,
    this.textInputAction,
    this.keyboardType,
    this.inputFormatters,
    this.style,
    this.hintStyle,
    this.errorStyle,
    this.height = 52,
    this.main = false,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.textAlign = TextAlign.start,
    this.enabled = true,
    this.horizontalPadding = 22,
  });

  @override
  State<NeuTextField> createState() => _NeuTextFieldState();
}

class _NeuTextFieldState extends State<NeuTextField> {
  TextEditingController? _ownCtrl;
  FocusNode? _ownFocus;
  bool _focused = false;

  TextEditingController get _ctrl =>
      widget.controller ?? (_ownCtrl ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant NeuTextField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  void _onFocus() {
    if (_focused != _focus.hasFocus) {
      setState(() => _focused = _focus.hasFocus);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    _ownCtrl?.dispose();
    super.dispose();
  }

  static const _noBorder = InputBorder.none;

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: widget.validator == null
          ? null
          : (_) => widget.validator!(_ctrl.text),
      builder: (field) {
        final hasError = field.hasError;
        final textField = TextField(
          controller: _ctrl,
          focusNode: _focus,
          obscureText: widget.obscureText,
          textInputAction: widget.textInputAction,
          keyboardType: widget.keyboardType,
          inputFormatters: widget.inputFormatters,
          style: widget.style,
          textAlign: widget.textAlign,
          enabled: widget.enabled,
          textAlignVertical: TextAlignVertical.center,
          cursorColor:
              widget.main ? AppColors.violetFocus : AppColors.violetInk,
          onChanged: (v) {
            field.didChange(v);
            widget.onChanged?.call(v);
          },
          onSubmitted: widget.onSubmitted,
          // Mobile mặc định KHÔNG bỏ focus khi chạm ra ngoài → con trỏ + bàn
          // phím cứ nằm lại. Vỏ neu bọc TextFieldTapRegion bên dưới nên chạm
          // vào prefix/suffix (vd nút hiện mật khẩu) không tính là "ra ngoài".
          onTapOutside: (_) => _focus.unfocus(),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: widget.hintStyle,
            isCollapsed: true,
            filled: false,
            contentPadding: EdgeInsets.zero,
            border: _noBorder,
            enabledBorder: _noBorder,
            focusedBorder: _noBorder,
            errorBorder: _noBorder,
            focusedErrorBorder: _noBorder,
            disabledBorder: _noBorder,
          ),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NeuErrorShake(
              error: field.errorText,
              child: TextFieldTapRegion(
                child: NeuInsetShell(
                  height: widget.height,
                  focused: _focused,
                  hasError: hasError,
                  main: widget.main,
                  child: Row(
                    children: [
                      if (widget.prefixIcon != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: widget.prefixIcon,
                        ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: widget.prefixIcon != null
                                ? 10
                                : widget.horizontalPadding,
                            right: widget.suffixIcon != null
                                ? (widget.horizontalPadding > 12 ? 0 : 4)
                                : widget.horizontalPadding,
                          ),
                          child: textField,
                        ),
                      ),
                      if (widget.suffixIcon != null)
                        Padding(
                          padding: EdgeInsets.only(
                            right: widget.horizontalPadding > 12
                                ? 4
                                : widget.horizontalPadding,
                          ),
                          child: widget.suffixIcon,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            NeuFieldError(
              message: hasError ? field.errorText : null,
              style: widget.errorStyle,
            ),
          ],
        );
      },
    );
  }
}

/// Field chỉ đọc (vd chọn ngày) dùng cùng vỏ inset.
class NeuTapField extends StatelessWidget {
  final String text;
  final bool isPlaceholder;
  final VoidCallback onTap;
  final IconData icon;
  final String? errorText;
  final TextStyle? style;
  final TextStyle? hintStyle;
  final TextStyle? errorStyle;
  final double height;
  final bool main;

  const NeuTapField({
    super.key,
    required this.text,
    required this.isPlaceholder,
    required this.onTap,
    this.icon = Icons.calendar_today_outlined,
    this.errorText,
    this.style,
    this.hintStyle,
    this.errorStyle,
    this.height = 52,
    this.main = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeuErrorShake(
          error: errorText,
          child: Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: NeuInsetShell(
                height: height,
                hasError: hasError,
                main: main,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: isPlaceholder ? hintStyle : style,
                      ),
                    ),
                    Icon(icon, color: NeuColors.hint, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
        NeuFieldError(message: errorText, style: errorStyle),
      ],
    );
  }
}
