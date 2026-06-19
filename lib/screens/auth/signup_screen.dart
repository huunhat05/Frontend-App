import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lastNameCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  // Figma-hosted asset (expires 7 days — replace with assets/images/welcome_logo.png)
  static const _logoUrl =
      'https://www.figma.com/api/mcp/asset/22e36e3b-d0a1-4717-9ddd-727e2ea8c36c';

  @override
  void dispose() {
    _lastNameCtrl.dispose();
    _firstNameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    await ref.read(authProvider).login();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: mq.size.height - mq.padding.top - mq.padding.bottom,
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // ── Top white area ────────────────────────────────────
                  Padding(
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
                          child: Text(
                            'Snaf',
                            style: GoogleFonts.balooBhai2(
                              fontSize: 44,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                              letterSpacing: -0.44,
                              height: 1.1,
                            ),
                          ),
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
                              style: GoogleFonts.balooBhai2(
                                fontSize: 36,
                                fontWeight: FontWeight.w400,
                                color: Colors.white,
                                letterSpacing: -0.36,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Subtitle
                        Center(
                          child: Text(
                            'Chào mừng bạn đến với snaf',
                            style: GoogleFonts.balooBhai2(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF808080),
                              letterSpacing: -0.17,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),

                  // ── Gradient card (fills remaining screen) ────────────
                  Expanded(
                    child: Container(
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
                            // Họ
                            _PillField(
                              hint: 'Họ',
                              controller: _lastNameCtrl,
                              textInputAction: TextInputAction.next,
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? 'Vui lòng nhập họ'
                                  : null,
                            ),
                            const SizedBox(height: 12),

                            // Tên
                            _PillField(
                              hint: 'Tên',
                              controller: _firstNameCtrl,
                              textInputAction: TextInputAction.next,
                              validator: (v) => (v?.trim().isEmpty ?? true)
                                  ? 'Vui lòng nhập tên'
                                  : null,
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
                                if (v.length < 6) return 'Tối thiểu 6 ký tự';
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Bạn đã có tài khoản ? ',
                                  style: GoogleFonts.balooBhai2(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black,
                                    letterSpacing: -0.15,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      context.go(AppRoutes.authLogin),
                                  child: Text(
                                    'Đăng nhập ngay',
                                    style: GoogleFonts.balooBhai2(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF5826A8),
                                      letterSpacing: -0.15,
                                    ),
                                  ),
                                ),
                              ],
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
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Pill-shaped text field ────────────────────────────────────────────────────

class _PillField extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;

  const _PillField({
    required this.hint,
    this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.textInputAction = TextInputAction.next,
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
        style: GoogleFonts.balooBhai2(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: Colors.black,
          letterSpacing: -0.18,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.balooBhai2(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF7A7A7A),
            letterSpacing: -0.18,
          ),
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
          errorStyle: GoogleFonts.balooBhai2(fontSize: 11),
        ),
      ),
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
            : Text(
                'Đăng ký',
                style: GoogleFonts.balooBhai2(
                  fontSize: 19,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                  letterSpacing: -0.19,
                ),
              ),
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
          child: Text(
            'Hoặc đăng ký với',
            style: GoogleFonts.balooBhai2(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Colors.black54,
              letterSpacing: -0.17,
            ),
          ),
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
          children: [
            Icon(icon, size: 24, color: Colors.black87),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.balooBhai2(
                fontSize: 17,
                fontWeight: FontWeight.w500,
                color: Colors.black,
                letterSpacing: -0.17,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
