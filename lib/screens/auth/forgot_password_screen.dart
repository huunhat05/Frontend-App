import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/navigation_types.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

// Static TextStyle cache.
class _FPS {
  static final heading = GoogleFonts.inter(
    fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
  );
  static final body = GoogleFonts.inter(
    fontSize: 14, color: AppColors.textSecondary, height: 1.5,
  );
  static final successTitle = GoogleFonts.inter(
    fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
  );
  static final successBody = GoogleFonts.inter(
    fontSize: 14, color: AppColors.textSecondary, height: 1.5,
  );
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _isLoading = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(seconds: 1)); // simulate API
    setState(() {
      _isLoading = false;
      _sent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Keep resizeToAvoidBottomInset true (default) so the system knows to
      // inset the Scaffold.  The SingleChildScrollView inside _FormView
      // handles the actual scrolling — this avoids the overflow/compression
      // jank that occurs when a bare Column is squeezed by the keyboard.
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _sent ? _SuccessView(email: _emailCtrl.text) : _FormView(
            formKey: _formKey,
            emailCtrl: _emailCtrl,
            isLoading: _isLoading,
            onSubmit: _submit,
          ),
        ),
      ),
    );
  }
}

class _FormView extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final bool isLoading;
  final VoidCallback onSubmit;

  const _FormView({
    required this.formKey,
    required this.emailCtrl,
    required this.isLoading,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    // SingleChildScrollView prevents the Column from being compressed (causing
    // overflow errors and relayout jank) when the keyboard opens.  The scroll
    // view absorbs the inset and lets the content scroll up instead of being
    // squeezed by Scaffold.resizeToAvoidBottomInset.
    return SingleChildScrollView(
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            IconButton(
              onPressed: () => context.go(AppRoutes.authLogin),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 40),

            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.lock_reset_rounded,
                  color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 24),

            Text('Quên mật khẩu?', style: _FPS.heading),
            const SizedBox(height: 8),
            Text(
              'Nhập email để nhận link đặt lại\nmật khẩu của bạn.',
              style: _FPS.body,
            ),
            const SizedBox(height: 36),

            AppTextField(
              label: 'Email',
              hint: 'ten@example.com',
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              prefixIcon: const Icon(Icons.mail_outline_rounded,
                  color: AppColors.textHint, size: 20),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Vui lòng nhập email';
                if (!v.contains('@')) return 'Email không hợp lệ';
                return null;
              },
            ),
            const SizedBox(height: 28),

            AppButton(
              label: 'Gửi link đặt lại',
              onPressed: onSubmit,
              isLoading: isLoading,
            ),
            // Bottom padding so the button clears the keyboard when scrolled.
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _SuccessView extends StatelessWidget {
  final String email;

  const _SuccessView({required this.email});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: AppColors.successLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_circle_outline_rounded,
              color: AppColors.success, size: 44),
        ),
        const SizedBox(height: 28),
        Text('Email đã được gửi!', style: _FPS.successTitle),
        const SizedBox(height: 12),
        Text(
          'Chúng tôi đã gửi link đặt lại mật khẩu đến\n$email',
          textAlign: TextAlign.center,
          style: _FPS.successBody,
        ),
        const SizedBox(height: 40),
        AppButton(
          label: 'Quay lại đăng nhập',
          onPressed: () => context.go(AppRoutes.authLogin),
        ),
      ],
    );
  }
}
