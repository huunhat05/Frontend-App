import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';

// ── Static TextStyle cache ─────────────────────────────────────────────────────
// GoogleFonts.balooBhai2() thực hiện kiểm tra font mỗi lần gọi — hoisting sang
// static field giúp chỉ resolve một lần trong toàn bộ vòng đời app.
class _FPS {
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
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19,
    fontWeight: FontWeight.w500,
    color: Colors.black,
    letterSpacing: -0.19,
  );
  static final backToLogin = GoogleFonts.balooBhai2(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8),
    letterSpacing: -0.15,
  );
}

// ── Screen ─────────────────────────────────────────────────────────────────────

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

// Regex kiểm tra định dạng email cơ bản.
final _emailRegex =
    RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$');

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  // ── Submit ────────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final email = _emailCtrl.text.trim();

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .forgotPassword(email);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nếu email tồn tại, mã OTP đã được gửi. Vui lòng kiểm tra hộp thư.',
          ),
          backgroundColor: Color(0xFF5826A8),
        ),
      );
      // Chuyển sang màn đặt lại mật khẩu, truyền email qua query param.
      context.go(
        '${AppRoutes.authResetPassword}?email=${Uri.encodeComponent(email)}',
      );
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
        // Bọc trong SingleChildScrollView: nếu nội dung card cao hơn không
        // gian còn lại (Expanded phía trên), Column KHÔNG được phép cuộn sẽ
        // bị RenderFlex overflow và đẩy "Quay lại đăng nhập" ra ngoài vùng
        // hiển thị/chạm được trên màn hình nhỏ — khiến nút trông như "bấm
        // không ăn". Cho phép cuộn ở đây đảm bảo mọi phần tử luôn có thể kéo
        // tới và bấm được.
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Email field
              _PillField(
                hint: 'Email của bạn',
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Vui lòng nhập email';
                  }
                  if (!_emailRegex.hasMatch(v.trim())) {
                    return 'Email không hợp lệ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Gửi OTP button
              _SubmitButton(
                label: 'Gửi mã OTP',
                isLoading: _isLoading,
                onPressed: _submit,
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
                  child: Text('Quay lại đăng nhập', style: _FPS.backToLogin),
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
          Center(child: Text('Snaf', style: _FPS.appName)),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Quên mật khẩu',
              textAlign: TextAlign.center,
              style: _FPS.heading,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Nhập email đã đăng ký. Chúng tôi sẽ gửi\nmã OTP để đặt lại mật khẩu của bạn.',
              textAlign: TextAlign.center,
              style: _FPS.subtitle,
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

// ── Pill-shaped text field ─────────────────────────────────────────────────────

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

  const _PillField({
    required this.hint,
    this.controller,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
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
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  const _SubmitButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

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
            : Text(label, style: _FPS.submitButton),
      ),
    );
  }
}
