import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/api_response.dart';
import '../../data/repositories/auth_repository.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/neu/neu.dart';

// Static TextStyle cache for the login screen.
// Resolving GoogleFonts.balooBhai2() on every widget rebuild triggers an
// internal font-readiness check (and potential first-use network fetch on
// devices that haven't cached the font yet). Hoisting to static fields means
// the lookup runs at most once per app process.
class _LS {
  static final appName = GoogleFonts.balooBhai2(
    fontSize: 44, fontWeight: FontWeight.w700,
    color: Colors.black, letterSpacing: -0.44, height: 1.1,
  );
  static final heading = GoogleFonts.balooBhai2(
    fontSize: 40, fontWeight: FontWeight.w400,
    color: Colors.black, letterSpacing: -0.40, height: 0.9,
  );
  static final subtitle = GoogleFonts.balooBhai2(
    fontSize: 16, fontWeight: FontWeight.w400,
    color: Colors.black, letterSpacing: -0.17,
  );
  static final forgotPassword = GoogleFonts.balooBhai2(
    fontSize: 13, fontWeight: FontWeight.w500,
    color: const Color(0xFF5826A8), letterSpacing: -0.13,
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
  static final headingCompact = GoogleFonts.balooBhai2(
    fontSize: 34, fontWeight: FontWeight.w400,
    color: Colors.black, letterSpacing: -0.34, height: 0.9,
  );
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19, fontWeight: FontWeight.w700,
    color: const Color(0xFF5826A8), letterSpacing: -0.19,
  );
  static final socialButton = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w600,
    color: Colors.black, letterSpacing: -0.17,
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

// Simple email format regex (allows common addresses; intentionally not RFC 5321 exhaustive).
final _emailRegex = RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$');

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  // Figma-hosted asset (expires 7 days — replace with assets/images/welcome_logo.png)
  static const _logoUrl =
      'https://www.figma.com/api/mcp/asset/66882031-2d55-4fb5-b6ca-b29e4ecca99b';

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading || _isGoogleLoading) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .login(_emailCtrl.text.trim(), _passwordCtrl.text);
      // Redirect handled by GoRouter auth listener — no navigation call needed.
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'account_not_verified') {
        // Navigate to OTP screen so the user can verify their account.
        final email = _emailCtrl.text.trim();
        context.go('${AppRoutes.authVerifyOtp}?email=${Uri.encodeComponent(email)}');
        return;
      }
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

  Future<void> _signInWithGoogle() async {
    if (_isLoading || _isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    try {
      await ref.read(authNotifierProvider.notifier).loginWithGoogle();
      // Redirect handled by GoRouter auth listener — no navigation call needed.
    } on ApiException catch (e) {
      if (!mounted) return;
      // User tự huỷ account chooser — không hiện lỗi.
      if (e.code == AuthRepository.googleCanceledCode) return;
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
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Build the stable, non-inset-dependent subtrees here so they are
    // constructed once per logical rebuild (obscure-toggle, loading state)
    // and passed as references into _LoginLayoutShell.  During the keyboard
    // animation _LoginLayoutShell rebuilds because it reads MediaQuery, but
    // Flutter sees the same widget instances for topArea/card and skips
    // rebuilding those expensive subtrees on every inset-animation frame.

    // The card widget contains the form controls that depend on local state
    // (_obscurePassword, _isLoading), so it is rebuilt only when setState is
    // called for those — not on every inset frame.
    // Màn thấp (vd 360x640): thu nhỏ CTA/input/khoảng cách để không phải
    // cuộn khi bàn phím đóng. sizeOf không phụ thuộc viewInsets.
    final compact = neuCompact(context);
    final fieldH = compact ? 48.0 : 52.0;
    final gap = compact ? 10.0 : 14.0;

    final card = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: NeuColors.authSheetBg,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(NeuRadius.authSheet),
          topRight: Radius.circular(NeuRadius.authSheet),
        ),
        boxShadow: NeuShadows.authSheet,
      ),
      padding: EdgeInsets.fromLTRB(26, compact ? 24 : 36, 26, compact ? 20 : 34),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // Email
            _PillField(
              hint: 'Email',
              height: fieldH,
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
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
            SizedBox(height: gap),

            // Mật khẩu
            _PillField(
              hint: 'Mật khẩu',
              height: fieldH,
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
                return null;
              },
            ),
            const SizedBox(height: 8),

            // Quên mật khẩu?
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => context
                    .go(AppRoutes.authForgotPassword),
                child: Text(
                  'Quên mật khẩu?',
                  style: _LS.forgotPassword,
                ),
              ),
            ),
            SizedBox(height: compact ? 10 : 14),

            // Đăng nhập button
            _LoginButton(
              isLoading: _isLoading,
              onPressed: _submit,
              compact: compact,
            ),
            SizedBox(height: compact ? 10 : 14),

            // "Chưa có tài khoản?"
            // Wrapped in FittedBox(scaleDown) to prevent
            // overflow on narrow screens — same fix as the
            // equivalent row in signup_screen.dart.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Chưa có tài khoản ? ',
                    style: _LS.accountText,
                  ),
                  GestureDetector(
                    onTap: () =>
                        context.go(AppRoutes.authSignup),
                    child: Text(
                      'Đăng ký ngay',
                      style: _LS.accountLink,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 16 : 26),

            // "— Hoặc đăng nhập với —"
            const _OrDivider(label: 'Hoặc đăng nhập với'),
            SizedBox(height: compact ? 12 : 18),

            // Social buttons
            Row(
              children: [
                Expanded(
                  child: _SocialButton(
                    label: 'Google',
                    icon: Icons.g_mobiledata_rounded,
                    onPressed: _signInWithGoogle,
                    isLoading: _isGoogleLoading,
                    compact: compact,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _SocialButton(
                    label: 'Facebook',
                    icon: Icons.facebook_rounded,
                    onPressed: () {},
                    compact: compact,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    // Top white area — does not depend on any local state, but is rebuilt
    // whenever _LoginScreenState rebuilds.  Passing it as a parameter into
    // _LoginLayoutShell prevents it from being recreated during
    // inset-animation frames (which only rebuild _LoginLayoutShell).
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
          SizedBox(height: compact ? 6 : 14),

          // App name — centered
          Center(
            child: Text('Snaf', style: _LS.appName),
          ),
          SizedBox(height: compact ? 8 : 18),

          // "chào mừng" — plain black (không có gradient như signup)
          Center(
            child: Text(
              'chào mừng',
              textAlign: TextAlign.center,
              style: compact ? _LS.headingCompact : _LS.heading,
            ),
          ),
          const SizedBox(height: 8),

          // Subtitle
          Center(
            child: Text(
              'Chào mừng bạn quay lại với snaf',
              textAlign: TextAlign.center,
              style: _LS.subtitle,
            ),
          ),
          SizedBox(height: compact ? 20 : 28),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9FFE3),
      body: SafeArea(
        // _LoginLayoutShell is the only widget that reads MediaQuery.viewInsets.
        // Isolating it here means the keyboard-animation rebuilds are confined
        // to this thin wrapper; the topArea and card subtrees passed in are
        // not re-inflated on every inset-animation frame.
        child: _LoginLayoutShell(topArea: topArea, card: card),
      ),
    );
  }
}

// ── Layout shell — isolated MediaQuery consumer ───────────────────────────────
//
// This StatelessWidget is the ONLY place that reads MediaQuery.viewInsets.
// During keyboard open/close animations Flutter rebuilds every widget that
// called MediaQuery.of(context) or MediaQuery.viewInsetsOf(context) on each
// frame.  By keeping topArea and card as constructor fields (widget
// references), Flutter's element reconciliation skips rebuilding those
// subtrees — they are already mounted and their keys have not changed.
//
// Without this isolation, _LoginScreenState.build() would re-run on every
// animation frame, recreating Container, Form, Column, TextFormField, and all
// their decoration objects from scratch each frame, which is the jank source.

class _LoginLayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _LoginLayoutShell({required this.topArea, required this.card});

  @override
  Widget build(BuildContext context) {
    // viewInsets changes every frame during keyboard animation — this is the
    // only widget that pays that rebuild cost.
    final mq = MediaQuery.of(context);
    final keyboardOpen = mq.viewInsets.bottom > 0;
    final fullHeight = mq.size.height - mq.padding.top - mq.padding.bottom;

    // Cùng pattern với signup_screen.dart: luôn bọc trong
    // SingleChildScrollView + ConstrainedBox(minHeight). Layout cũ
    // (Column + Expanded không cuộn) có thể RenderFlex overflow ở màn
    // 360x640 sau khi thêm độ dày/bóng neu. Khi nội dung vừa màn hình thì
    // maxScrollExtent = 0 nên màn vẫn đứng yên.
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: keyboardOpen ? 0 : fullHeight,
        ),
        child: keyboardOpen
            // Keyboard open: card sizes to its own content.
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [topArea, card],
              )
            // Keyboard closed: card fills the remaining screen.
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
// GoogleFonts.balooBhai2() triggers a font-load check and potential network
// request on first call; hoisting to static fields means it resolves once.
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
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final TextInputType keyboardType;
  final double height;

  const _PillField({
    required this.hint,
    this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    // Neu input lõm — viền focus/error là BoxShadow ôm pill (không Border).
    return NeuTextField(
      hint: hint,
      height: height,
      controller: controller,
      obscureText: obscureText,
      validator: validator,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
      suffixIcon: suffixIcon,
      style: _PillFieldStyles.input,
      hintStyle: _PillFieldStyles.hint,
      errorStyle: _PillFieldStyles.errorText,
    );
  }
}

// ── "Đăng nhập" submit button ─────────────────────────────────────────────────

class _LoginButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPressed;
  final bool compact;

  const _LoginButton({
    required this.isLoading,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return NeuButton(
      onPressed: onPressed,
      loading: isLoading,
      tone: NeuTones.authPurple,
      height: compact ? 50 : 54,
      depth: compact ? NeuDepth.m : NeuDepth.l,
      semanticLabel: 'Đăng nhập',
      child: Text('Đăng nhập', style: _LS.submitButton),
    );
  }
}

// ── "— Hoặc … với —" divider ──────────────────────────────────────────────────

class _OrDivider extends StatelessWidget {
  final String label;
  const _OrDivider({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1.5,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, Colors.black26],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: _LS.dividerLabel),
        ),
        Expanded(
          child: Container(
            height: 1.5,
            decoration: const BoxDecoration(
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

// ── Social login button ───────────────────────────────────────────────────────

class _SocialButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool isLoading;

  final bool compact;

  const _SocialButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return NeuButton(
        onPressed: onPressed,
        loading: isLoading,
        semanticLabel: label,
        tone: NeuTones.authWhite,
        height: compact ? 48 : 52,
        depth: compact ? NeuDepth.m : NeuDepth.l,
        spinnerColor: const Color(0xFF5826A8),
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
                style: _LS.socialButton,
              ),
            ),
          ],
        ),
    );
  }
}
