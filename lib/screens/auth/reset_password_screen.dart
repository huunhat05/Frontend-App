import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';

// ── Static TextStyle cache ─────────────────────────────────────────────────────
// Hoisting sang static field giúp GoogleFonts chỉ resolve một lần mỗi app process.
class _RPS {
  static final appName = GoogleFonts.balooBhai2(
    fontSize: 44,
    fontWeight: FontWeight.w700,
    color: Colors.black,
    letterSpacing: -0.44,
    height: 1.1,
  );
  static final heading = GoogleFonts.balooBhai2(
    fontSize: 34,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    letterSpacing: -0.34,
    height: 1.1,
  );
  static final subtitle = GoogleFonts.balooBhai2(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: const Color(0xFF808080),
    letterSpacing: -0.15,
  );
  static final emailLabel = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8),
    letterSpacing: -0.14,
  );
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19,
    fontWeight: FontWeight.w500,
    color: Colors.black,
    letterSpacing: -0.19,
  );
  static final resendNormal = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8),
    letterSpacing: -0.14,
  );
  static final resendDisabled = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF9A9A9A),
    letterSpacing: -0.14,
  );
  static final backToLogin = GoogleFonts.balooBhai2(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8),
    letterSpacing: -0.15,
  );
  static final passwordHint = GoogleFonts.balooBhai2(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    color: const Color(0xFF808080),
    letterSpacing: -0.11,
  );
}

// ── Screen ─────────────────────────────────────────────────────────────────────

class ResetPasswordScreen extends ConsumerStatefulWidget {
  /// Email được truyền từ màn quên mật khẩu qua query parameter.
  final String email;

  const ResetPasswordScreen({super.key, required this.email});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

// Regex kiểm tra mật khẩu: ít nhất 1 chữ thường, 1 chữ hoa, 1 chữ số.
final _passwordRegex = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).+$');

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _isResending = false;

  // Countdown cho nút "Gửi lại mã" (60 giây).
  static const _cooldownSeconds = 60;
  int _cooldownRemaining = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  // ── Submit (đặt lại mật khẩu) ────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .resetPassword(
            widget.email,
            _otpCtrl.text.trim(),
            _passwordCtrl.text,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại.',
          ),
          backgroundColor: Color(0xFF5826A8),
        ),
      );
      context.go(AppRoutes.authLogin);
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
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Resend OTP ────────────────────────────────────────────────────────────────

  Future<void> _resend() async {
    if (_cooldownRemaining > 0 || _isResending) return;
    setState(() => _isResending = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .forgotPassword(widget.email);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã gửi lại mã OTP, kiểm tra email của bạn.'),
          backgroundColor: Color(0xFF5826A8),
        ),
      );
      _startCooldown();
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
          content: Text('Không gửi được mã, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownRemaining = _cooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _cooldownRemaining--;
        if (_cooldownRemaining <= 0) t.cancel();
      });
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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
        // Bọc trong SingleChildScrollView: đây là màn có NHIỀU trường nhất
        // (OTP + mật khẩu mới + xác nhận + gợi ý + nút + resend + back-login)
        // nên rất dễ vượt quá không gian còn lại (Expanded phía trên) trên
        // màn hình nhỏ. Nếu Column không được phép cuộn, nó sẽ bị RenderFlex
        // overflow và đẩy "Quay lại đăng nhập" ra ngoài vùng hiển thị/chạm
        // được — khiến nút trông như "bấm không ăn" dù chữ vẫn render. Cho
        // phép cuộn ở đây đảm bảo mọi phần tử luôn có thể kéo tới và bấm được.
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Hiển thị email đích (chỉ đọc) — như verify_otp_screen
              Text(
                widget.email,
                style: _RPS.emailLabel,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // Mã OTP
              _PillField(
                hint: 'Nhập mã OTP',
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                textInputAction: TextInputAction.next,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Vui lòng nhập mã OTP';
                  }
                  if (v.trim().length < 4) {
                    return 'Mã OTP không hợp lệ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Mật khẩu mới
              _PillField(
                hint: 'Mật khẩu mới',
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFF7A7A7A),
                    size: 22,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Vui lòng nhập mật khẩu mới';
                  }
                  if (v.length < 8 || v.length > 64) {
                    return 'Mật khẩu phải từ 8 đến 64 ký tự';
                  }
                  if (!_passwordRegex.hasMatch(v)) {
                    return 'Mật khẩu cần có chữ hoa, chữ thường và chữ số';
                  }
                  return null;
                },
              ),
              // Gợi ý quy tắc mật khẩu
              Padding(
                padding: const EdgeInsets.only(left: 10, top: 4),
                child: Text(
                  '8–64 ký tự, gồm chữ hoa, chữ thường và ít nhất 1 chữ số.',
                  style: _RPS.passwordHint,
                ),
              ),
              const SizedBox(height: 12),

              // Xác nhận mật khẩu
              _PillField(
                hint: 'Xác nhận mật khẩu',
                controller: _confirmCtrl,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFF7A7A7A),
                    size: 22,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Vui lòng xác nhận mật khẩu';
                  }
                  if (v != _passwordCtrl.text) {
                    return 'Mật khẩu xác nhận không khớp';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Đặt lại mật khẩu button
              _SubmitButton(
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 18),

              // Gửi lại mã OTP với cooldown
              _ResendRow(
                isLoading: _isResending,
                cooldownRemaining: _cooldownRemaining,
                onResend: _resend,
              ),
              const SizedBox(height: 18),

              // Quay lại đăng nhập
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.go(AppRoutes.authLogin),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text('Quay lại đăng nhập', style: _RPS.backToLogin),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final topArea = Padding(
      padding: const EdgeInsets.fromLTRB(26, 14, 26, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 14),
          Center(child: Text('Snaf', style: _RPS.appName)),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Đặt lại mật khẩu',
              textAlign: TextAlign.center,
              style: _RPS.heading,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Nhập mã OTP đã gửi qua email và\nmật khẩu mới của bạn.',
              textAlign: TextAlign.center,
              style: _RPS.subtitle,
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );

    return Scaffold(
      // Màu nền kem xanh nhạt theo thiết kế mới.
      backgroundColor: const Color(0xFFF9FFE3),
      body: SafeArea(
        child: _LayoutShell(topArea: topArea, card: card),
      ),
    );
  }
}

// ── Layout shell — isolated MediaQuery consumer ───────────────────────────────

class _LayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _LayoutShell({required this.topArea, required this.card});

  @override
  Widget build(BuildContext context) {
    // topArea chiếm chiều cao tự nhiên, card lấp phần còn lại qua Expanded.
    // Cuộn (khi cần) đã được xử lý BÊN TRONG card — xem SingleChildScrollView
    // bọc Form's Column ở trên — nên layout ở đây luôn có thể giữ nguyên bất
    // kể bàn phím đóng/mở hay nội dung dài ngắn thế nào.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [topArea, Expanded(child: card)],
    );
  }
}

// ── Pill-shaped text field (hỗ trợ obscureText, suffixIcon, inputFormatters) ───

class _PillFieldStyles {
  static final input = GoogleFonts.balooBhai2(
    fontSize: 18,
    fontWeight: FontWeight.w500,
    color: Colors.black,
    letterSpacing: -0.18,
  );
  static final hint = GoogleFonts.balooBhai2(
    fontSize: 18,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF7A7A7A),
    letterSpacing: -0.18,
  );
  static final errorText = GoogleFonts.balooBhai2(fontSize: 11);
}

class _PillField extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final Widget? suffixIcon;

  const _PillField({
    required this.hint,
    this.controller,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.obscureText = false,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      obscureText: obscureText,
      style: _PillFieldStyles.input,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _PillFieldStyles.hint,
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 50),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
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
    );
  }
}

// ── Submit button ──────────────────────────────────────────────────────────────

class _SubmitButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPressed;

  const _SubmitButton({required this.isLoading, required this.onPressed});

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
            : Text('Đặt lại mật khẩu', style: _RPS.submitButton),
      ),
    );
  }
}

// ── Resend row ─────────────────────────────────────────────────────────────────

class _ResendRow extends StatelessWidget {
  final bool isLoading;
  final int cooldownRemaining;
  final VoidCallback onResend;

  const _ResendRow({
    required this.isLoading,
    required this.cooldownRemaining,
    required this.onResend,
  });

  @override
  Widget build(BuildContext context) {
    final inCooldown = cooldownRemaining > 0;
    final disabled = isLoading || inCooldown;

    final label = inCooldown
        ? 'Gửi lại mã (${cooldownRemaining}s)'
        : isLoading
            ? 'Đang gửi...'
            : 'Gửi lại mã';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: disabled ? null : onResend,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label,
          style: disabled ? _RPS.resendDisabled : _RPS.resendNormal,
        ),
      ),
    );
  }
}
