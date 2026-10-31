import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/app_messages.dart';
import '../../utils/validators.dart';
import '../../data/models/api_response.dart';
import '../../data/repositories/auth_repository.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/brand/app_logo.dart';
import '../../widgets/auth/auth_hero.dart';
import '../../widgets/auth/google_auth_button.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

// Cache TextStyle static: tránh gọi GoogleFonts.balooBhai2() mỗi lần rebuild (kiểm tra font, có thể fetch mạng), chỉ tra cứu một lần mỗi process.
class _LS {
  static final forgotPassword = GoogleFonts.balooBhai2(
    fontSize: 13, fontWeight: FontWeight.w500,
    color: AppColors.violetInk, letterSpacing: -0.13,
  );
  static final accountText = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w500,
    color: Colors.black, letterSpacing: -0.15,
  );
  static final accountLink = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w500,
    color: AppColors.violetInk, letterSpacing: -0.15,
  );
  static final dividerLabel = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w700,
    color: Colors.black54, letterSpacing: -0.17,
  );
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19, fontWeight: FontWeight.w700,
    color: AppColors.violetInk, letterSpacing: -0.19,
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;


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
      // GoRouter auth listener tự redirect, không cần navigate.
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'account_not_verified') {
        // Chuyển sang màn OTP để user xác thực tài khoản.
        final email = _emailCtrl.text.trim();
        context.go('${AppRoutes.authVerifyOtp}?email=${Uri.encodeComponent(email)}');
        return;
      }
      AppToast.error(context, e.friendlyMessage);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, AppMessages.genericError);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_isLoading || _isGoogleLoading) return;
    setState(() => _isGoogleLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      await auth.loginWithGoogle();
      // GoRouter auth listener tự redirect, không cần navigate.
    } on ApiException catch (e) {
      if (!mounted) return;
      // User tự huỷ account chooser — không hiện lỗi.
      if (e.code == AuthRepository.googleCanceledCode) return;
      AppToast.error(context, e.friendlyMessage);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, AppMessages.genericError);
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Dựng sẵn các subtree không phụ thuộc inset: khi bàn phím animate, _LoginLayoutShell (đọc MediaQuery) rebuild
    // nhưng topArea/card là cùng instance nên Flutter bỏ qua rebuild chúng. Card chỉ rebuild khi setState (_obscurePassword, _isLoading).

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
                if (!isValidEmail(v.trim())) {
                  return 'Email không hợp lệ';
                }
                return null;
              },
            ),
            SizedBox(height: gap),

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
                  color: AppColors.authHint,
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

            _LoginButton(
              isLoading: _isLoading,
              onPressed: _submit,
              compact: compact,
            ),
            SizedBox(height: compact ? 10 : 14),

            // Bọc FittedBox(scaleDown) để tránh overflow trên màn hẹp (giống hàng tương tự ở signup_screen.dart).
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

            const _OrDivider(label: 'Hoặc đăng nhập với'),
            SizedBox(height: compact ? 12 : 18),

            GoogleAuthButton(
              onPressed: _signInWithGoogle,
              isLoading: _isGoogleLoading,
              compact: compact,
            ),
          ],
        ),
      ),
    );

    final topArea = AuthHeroHeader(
      title: 'Chào mừng trở lại',
      subtitle: 'Đăng nhập để tiếp tục theo dõi bữa ăn của bạn',
      compact: neuCompact(context),
    );

    return Scaffold(
      backgroundColor: BrandColors.top,
      body: AuthHeroBackground(
        child: SafeArea(
        // Chỉ widget này đọc MediaQuery.viewInsets, nên rebuild khi bàn phím animate gói gọn trong wrapper mỏng này.
        child: _LoginLayoutShell(topArea: topArea, card: card),
        ),
        ),
    );
  }
}

// Chỉ widget này đọc MediaQuery.viewInsets. Khi bàn phím animate, topArea và card truyền vào là cùng instance
// nên Flutter bỏ qua rebuild chúng; nếu không, build() của _LoginScreenState chạy lại mỗi frame và gây jank.

class _LoginLayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _LoginLayoutShell({required this.topArea, required this.card});

  @override
  Widget build(BuildContext context) {
    // viewInsets đổi mỗi frame khi bàn phím animate, chỉ widget này chịu chi phí rebuild đó.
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
            // Bàn phím mở: card co theo nội dung.
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [topArea, card],
              )
            // Bàn phím đóng: card lấp phần màn hình còn lại.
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


// Cache TextStyle static để tránh tra cứu GoogleFonts mỗi lần rebuild.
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
    color: AppColors.authHint,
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
        // Flexible: màn hẹp / chữ hệ thống phóng to thì nhãn co lại (…) thay
        // vì đẩy Row tràn ngang.
        Flexible(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              style: _LS.dividerLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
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
