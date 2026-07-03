import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/api_response.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';

// Static TextStyle cache — same rationale as login_screen.dart.
class _SS {
  static final appName = GoogleFonts.balooBhai2(
    fontSize: 44, fontWeight: FontWeight.w700,
    color: Colors.black, letterSpacing: -0.44, height: 1.1,
  );
  static final gradientHeading = GoogleFonts.balooBhai2(
    fontSize: 36, fontWeight: FontWeight.w400,
    color: Colors.white, letterSpacing: -0.36,
  );
  static final subtitle = GoogleFonts.balooBhai2(
    fontSize: 16, fontWeight: FontWeight.w400,
    color: const Color(0xFF808080), letterSpacing: -0.17,
  );
  static final accountText = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w500,
    color: Colors.black, letterSpacing: -0.15,
  );
  static final accountLink = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8), letterSpacing: -0.15,
  );
  static final dividerLabel = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w700,
    color: Colors.black54, letterSpacing: -0.17,
  );
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19, fontWeight: FontWeight.w500,
    color: Colors.black, letterSpacing: -0.19,
  );
  static final socialButton = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w500,
    color: Colors.black, letterSpacing: -0.17,
  );
}

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

// Simple email format regex (mirrors login_screen.dart).
final _emailRegexSS = RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$');

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  DateTime? _dob;
  String? _gender; // 'MALE' | 'FEMALE' | 'OTHER'
  bool _dobTouched = false;
  bool _genderTouched = false;

  // Figma-hosted asset (expires 7 days — replace with assets/images/welcome_logo.png)
  static const _logoUrl =
      'https://www.figma.com/api/mcp/asset/22e36e3b-d0a1-4717-9ddd-727e2ea8c36c';

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String? get _dobError {
    if (_dob == null) return 'Vui lòng chọn ngày sinh';
    if (!_dob!.isBefore(DateTime.now())) return 'Ngày sinh phải ở quá khứ';
    return null;
  }

  String? get _genderError =>
      _gender == null ? 'Vui lòng chọn giới tính' : null;

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = _dob ?? DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Chọn ngày sinh',
    );
    if (picked != null) {
      setState(() {
        _dob = picked;
        _dobTouched = true;
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _dobTouched = true;
      _genderTouched = true;
    });
    final formValid = _formKey.currentState!.validate();
    if (!formValid || _dobError != null || _genderError != null) return;
    setState(() => _isLoading = true);
    try {
      final dobStr =
          '${_dob!.year.toString().padLeft(4, '0')}-'
          '${_dob!.month.toString().padLeft(2, '0')}-'
          '${_dob!.day.toString().padLeft(2, '0')}';

      await ref.read(authNotifierProvider.notifier).register(
            _emailCtrl.text.trim(),
            _passwordCtrl.text,
            fullName: _fullNameCtrl.text.trim(),
            dob: dobStr,
            gender: _gender,
          );

      if (!mounted) return;
      final email = _emailCtrl.text.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng kiểm tra email lấy mã OTP'),
          backgroundColor: Color(0xFF5826A8),
        ),
      );
      context.go('${AppRoutes.authVerifyOtp}?email=${Uri.encodeComponent(email)}');
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.friendlyMessage),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Có lỗi xảy ra, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Build the stable, non-inset-dependent subtrees here so they are
    // constructed once per logical rebuild (obscure-toggle, loading state)
    // and passed as references into _SignupLayoutShell.  During the keyboard
    // animation _SignupLayoutShell rebuilds because it reads MediaQuery, but
    // Flutter sees the same widget instances for topArea/card and skips
    // rebuilding those expensive subtrees on every inset-animation frame.

    // The card widget contains the form controls that depend on local state
    // (_obscurePassword, _isLoading), so it is rebuilt only when setState is
    // called for those — not on every inset frame.
    final card = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.31, 1.0],
          colors: [Color(0xFFE8D0F2), Color(0xFFD7FDFE)],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(74),
          topRight: Radius.circular(74),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(26, 36, 26, 40),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // Họ và tên
            _PillField(
              hint: 'Họ và tên',
              controller: _fullNameCtrl,
              textInputAction: TextInputAction.next,
              validator: (v) => (v?.trim().isEmpty ?? true)
                  ? 'Vui lòng nhập họ và tên'
                  : null,
            ),
            const SizedBox(height: 12),

            // Ngày sinh
            _DatePillField(
              hint: 'Ngày sinh',
              date: _dob,
              onTap: _pickDob,
              errorText: _dobTouched ? _dobError : null,
            ),
            const SizedBox(height: 12),

            // Giới tính
            _GenderSelector(
              value: _gender,
              onChanged: (g) => setState(() {
                _gender = g;
                _genderTouched = true;
              }),
              errorText: _genderTouched ? _genderError : null,
            ),
            const SizedBox(height: 12),

            // Email (sent to backend for register)
            _PillField(
              hint: 'Email',
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vui lòng nhập email';
                }
                if (!_emailRegexSS.hasMatch(v.trim())) {
                  return 'Email không hợp lệ';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),

            // Mật khẩu
            _PillField(
              hint: 'Mật khẩu',
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: const Color(0xFF7A7A7A),
                  size: 22,
                ),
                onPressed: () => setState(
                  () => _obscurePassword = !_obscurePassword,
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Vui lòng nhập mật khẩu';
                }
                if (v.length < 8) return 'Tối thiểu 8 ký tự';
                if (v.length > 64) return 'Tối đa 64 ký tự';
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Đăng ký button
            _SignupButton(
              isLoading: _isLoading,
              onPressed: _submit,
            ),
            const SizedBox(height: 18),

            // "Bạn đã có tài khoản ?"
            // Wrapped in FittedBox(scaleDown) so the row
            // stays on a single centred line and simply
            // scales down the ~16 px when the screen is
            // narrow, rather than overflowing or wrapping.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bạn đã có tài khoản ? ',
                    style: _SS.accountText,
                  ),
                  GestureDetector(
                    onTap: () =>
                        context.go(AppRoutes.authLogin),
                    child: Text(
                      'Đăng nhập ngay',
                      style: _SS.accountLink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // "— Hoặc đăng ký với —"
            const _OrDivider(),
            const SizedBox(height: 20),

            // Social buttons
            Row(
              children: [
                Expanded(
                  child: _SocialButton(
                    label: 'Google',
                    icon: Icons.g_mobiledata_rounded,
                    onPressed: () {},
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _SocialButton(
                    label: 'Facebook',
                    icon: Icons.facebook_rounded,
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    // Top white area — does not depend on any local state, but is rebuilt
    // whenever _SignupScreenState rebuilds.  Passing it as a parameter into
    // _SignupLayoutShell prevents it from being recreated during
    // inset-animation frames (which only rebuild _SignupLayoutShell).
    // ShaderMask (gradient heading) is an expensive operation avoided this way.
    final topArea = Padding(
      padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Small logo (top-left)
          CachedNetworkImage(
            imageUrl: _logoUrl,
            width: 52,
            errorWidget: (_, __, ___) =>
                const SizedBox(width: 52, height: 34),
          ),
          const SizedBox(height: 14),

          // App name — centered
          Center(
            child: Text('Snaf', style: _SS.appName),
          ),
          const SizedBox(height: 18),

          // Gradient title
          Center(
            child: ShaderMask(
              shaderCallback: (bounds) =>
                  const LinearGradient(
                colors: [Color(0xFFE1B1E8), Color(0xFFBDFFFE)],
              ).createShader(
                Rect.fromLTWH(0, 0, bounds.width, bounds.height),
              ),
              blendMode: BlendMode.srcIn,
              child: Text(
                'Tạo tài khoản mới',
                textAlign: TextAlign.center,
                style: _SS.gradientHeading,
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Subtitle
          Center(
            child: Text(
              'Chào mừng bạn đến với snaf',
              style: _SS.subtitle,
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9FFE3),
      body: SafeArea(
        // _SignupLayoutShell is the only widget that reads MediaQuery.viewInsets.
        // Isolating it here means the keyboard-animation rebuilds are confined
        // to this thin wrapper; the topArea and card subtrees passed in are
        // not re-inflated on every inset-animation frame.
        child: _SignupLayoutShell(topArea: topArea, card: card),
      ),
    );
  }
}

// ── Layout shell — isolated MediaQuery consumer ───────────────────────────────
//
// Mirrors the approach in login_screen.dart: confine the MediaQuery.viewInsets
// read to this single widget.  The topArea (containing ShaderMask + gradient
// heading + CachedNetworkImage) and card (containing Form + three TextFormFields
// with OutlineInputBorders + gradient BoxDecoration) are passed as parameters so
// Flutter's element reconciliation skips rebuilding them on each animation frame.

class _SignupLayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _SignupLayoutShell({required this.topArea, required this.card});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboardOpen = mq.viewInsets.bottom > 0;
    final fullHeight = mq.size.height - mq.padding.top - mq.padding.bottom;

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: keyboardOpen ? 0 : fullHeight,
        ),
        child: keyboardOpen
            // Keyboard open: plain Column, no IntrinsicHeight — card
            // sizes to its own content, which is fine because the
            // keyboard is covering the bottom of the screen anyway.
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [topArea, card],
              )
            // Keyboard closed: full-height IntrinsicHeight layout so
            // the card fills the remaining screen exactly, matching
            // the original visual design.
            : IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [topArea, Expanded(child: card)],
                ),
              ),
      ),
    );
  }
}

// ── Pill-shaped text field ────────────────────────────────────────────────────

// Static TextStyle caches — avoids a GoogleFonts lookup on every rebuild.
class _PillFieldStyles {
  static final input = GoogleFonts.balooBhai2(
    fontSize: 18, fontWeight: FontWeight.w500,
    color: Colors.black, letterSpacing: -0.18,
  );
  static final hint = GoogleFonts.balooBhai2(
    fontSize: 18, fontWeight: FontWeight.w500,
    color: const Color(0xFF7A7A7A), letterSpacing: -0.18,
  );
  static final errorText = GoogleFonts.balooBhai2(fontSize: 11);
}

class _PillField extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final TextInputType keyboardType;

  const _PillField({
    required this.hint,
    this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        validator: validator,
        textInputAction: textInputAction,
        keyboardType: keyboardType,
        style: _PillFieldStyles.input,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: _PillFieldStyles.hint,
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(53),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(53),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(53),
            borderSide: const BorderSide(
              color: Color(0xFF5826A8),
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(53),
            borderSide: const BorderSide(color: Colors.red, width: 1),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(53),
            borderSide: const BorderSide(color: Colors.red, width: 1.5),
          ),
          errorStyle: _PillFieldStyles.errorText,
        ),
      ),
    );
  }
}

// ── Pill-shaped read-only date picker field ───────────────────────────────────

class _DatePillField extends StatelessWidget {
  final String hint;
  final DateTime? date;
  final VoidCallback onTap;
  final String? errorText;

  const _DatePillField({
    required this.hint,
    required this.date,
    required this.onTap,
    this.errorText,
  });

  String get _formatted {
    final d = date!;
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year.toString().padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(53),
          onTap: onTap,
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(53),
              border: Border.all(
                color: hasError
                    ? Colors.red
                    : Colors.transparent,
                width: hasError ? 1 : 0,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    date == null ? hint : _formatted,
                    style: date == null
                        ? _PillFieldStyles.hint
                        : _PillFieldStyles.input,
                  ),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  color: Color(0xFF7A7A7A),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 22, top: 4),
            child: Text(
              errorText!,
              style: _PillFieldStyles.errorText.copyWith(color: Colors.red),
            ),
          ),
      ],
    );
  }
}

// ── Gender selector (pill chips: Nam / Nữ / Khác) ─────────────────────────────

class _GenderSelector extends StatelessWidget {
  final String? value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  const _GenderSelector({
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  static const _options = [
    ('MALE', 'Nam'),
    ('FEMALE', 'Nữ'),
    ('OTHER', 'Khác'),
  ];

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(53),
            border: Border.all(
              color: hasError ? Colors.red : Colors.transparent,
              width: hasError ? 1 : 0,
            ),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: _options.map((opt) {
              final (code, label) = opt;
              final selected = value == code;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 42,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF5826A8)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(53),
                    ),
                    child: Text(
                      label,
                      style: _PillFieldStyles.input.copyWith(
                        fontSize: 15,
                        color: selected ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 22, top: 4),
            child: Text(
              errorText!,
              style: _PillFieldStyles.errorText.copyWith(color: Colors.red),
            ),
          ),
      ],
    );
  }
}

// ── "Đăng ký" submit button ──────────────────────────────────────────────────

class _SignupButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPressed;

  const _SignupButton({required this.isLoading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(53),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF5826A8),
                ),
              )
            : Text('Đăng ký', style: _SS.submitButton),
      ),
    );
  }
}

// ── "— Hoặc đăng ký với —" divider ──────────────────────────────────────────

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1.5,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, Colors.black26],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('Hoặc đăng ký với', style: _SS.dividerLabel),
        ),
        Expanded(
          child: Container(
            height: 1.5,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.black26, Colors.transparent],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Social login button (Google / Facebook) ──────────────────────────────────

class _SocialButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const _SocialButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(60),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: Colors.black87),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _SS.socialButton,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
