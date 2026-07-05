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
class _OS {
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
}

// ── Screen ─────────────────────────────────────────────────────────────────────

class VerifyOtpScreen extends ConsumerStatefulWidget {
  /// The email that was registered; passed via query parameter.
  final String email;

  const VerifyOtpScreen({super.key, required this.email});

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpCtrl = TextEditingController();
  bool _isVerifying = false;
  bool _isResending = false;

  // Cooldown countdown for the "Gửi lại" button (60 seconds).
  static const _cooldownSeconds = 60;
  int _cooldownRemaining = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _otpCtrl.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  // ── Submit (verify OTP) ──────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isVerifying = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .verifyOtp(widget.email, _otpCtrl.text.trim());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Xác thực thành công, hãy đăng nhập'),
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
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  // ── Resend OTP ───────────────────────────────────────────────────────────────

  Future<void> _resend() async {
    if (_cooldownRemaining > 0 || _isResending) return;
    setState(() => _isResending = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .resendOtp(widget.email);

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

  // ── Build ────────────────────────────────────────────────────────────────────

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
        // Bọc trong SingleChildScrollView: nếu nội dung card (email + OTP +
        // nút + resend + back-to-login) cao hơn không gian còn lại (Expanded
        // phía trên), Column KHÔNG được phép cuộn sẽ bị RenderFlex overflow
        // và đẩy "Quay lại đăng nhập" ra ngoài vùng hiển thị/chạm được trên
        // các màn hình nhỏ — khiến nút trông như "bấm không ăn". Cho phép
        // cuộn ở đây đảm bảo mọi phần tử luôn có thể kéo tới và bấm được.
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Email label
              Text(
                widget.email,
                style: _OS.emailLabel,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // OTP field
              _PillField(
                hint: 'Nhập mã OTP',
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                textInputAction: TextInputAction.done,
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
              const SizedBox(height: 20),

              // Xác thực button
              _SubmitButton(
                isLoading: _isVerifying,
                onPressed: _submit,
              ),
              const SizedBox(height: 18),

              // Gửi lại mã
              _ResendRow(
                isLoading: _isResending,
                cooldownRemaining: _cooldownRemaining,
                onResend: _resend,
              ),
              const SizedBox(height: 18),

              // Back to login
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.go(AppRoutes.authLogin),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text('Quay lại đăng nhập', style: _OS.backToLogin),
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
          Center(child: Text('Snaf', style: _OS.appName)),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Xác thực email',
              textAlign: TextAlign.center,
              style: _OS.heading,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Chúng tôi đã gửi mã OTP đến email bên dưới.\nVui lòng kiểm tra hộp thư và nhập mã.',
              textAlign: TextAlign.center,
              style: _OS.subtitle,
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9FFE3),
      body: SafeArea(
        child: _OtpLayoutShell(topArea: topArea, card: card),
      ),
    );
  }
}

// ── Layout shell ───────────────────────────────────────────────────────────────

class _OtpLayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _OtpLayoutShell({required this.topArea, required this.card});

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

// ── Pill-shaped text field ────────────────────────────────────────────────────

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

  const _PillField({
    required this.hint,
    this.controller,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: TextFormField(
        controller: controller,
        validator: validator,
        textInputAction: textInputAction,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        style: _PillFieldStyles.input,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: _PillFieldStyles.hint,
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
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
            : Text('Xác thực', style: _OS.submitButton),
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
          style: disabled ? _OS.resendDisabled : _OS.resendNormal,
        ),
      ),
    );
  }
}
