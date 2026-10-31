import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/auth/auth_hero.dart';
import '../../widgets/brand/app_logo.dart' show BrandColors;
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

class _OS {
  static final emailLabel = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.violetInk,
    letterSpacing: -0.14,
  );
  static final submitButton = GoogleFonts.balooBhai2(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: -0.19,
  );
  static final resendNormal = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.violetInk,
    letterSpacing: -0.14,
  );
  static final resendDisabled = GoogleFonts.balooBhai2(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.grayLight,
    letterSpacing: -0.14,
  );
  static final backToLogin = GoogleFonts.balooBhai2(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.violetInk,
    letterSpacing: -0.15,
  );
}


class VerifyOtpScreen extends ConsumerStatefulWidget {
  /// Email đã đăng ký, truyền qua query parameter.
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

  // Đếm ngược cooldown cho nút "Gửi lại" (60 giây).
  static const _cooldownSeconds = 60;
  int _cooldownRemaining = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _otpCtrl.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }


  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isVerifying = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .verifyOtp(widget.email, _otpCtrl.text.trim());

      if (!mounted) return;
      AppToast.success(context, AppMessages.otpVerified);
      context.go(AppRoutes.authLogin);
    } on ApiException catch (e) {
      if (!mounted) return;
      AppToast.error(context, e.friendlyMessage);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, AppMessages.genericError);
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }


  Future<void> _resend() async {
    if (_cooldownRemaining > 0 || _isResending) return;
    setState(() => _isResending = true);

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .resendOtp(widget.email);

      if (!mounted) return;
      AppToast.info(context, AppMessages.otpResent, icon: Icons.mark_email_unread_outlined);
      _startCooldown();
    } on ApiException catch (e) {
      if (!mounted) return;
      AppToast.error(context, e.friendlyMessage);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, AppMessages.otpResendFailed);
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


  @override
  Widget build(BuildContext context) {
    final compact = neuCompact(context);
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
      child: Form(
        key: _formKey,
        // Bọc SingleChildScrollView: nếu card cao hơn không gian còn lại, Column không cuộn sẽ RenderFlex overflow và đẩy nút "Quay lại đăng nhập" ra ngoài vùng bấm được trên màn nhỏ.
        // Padding đặt BÊN TRONG scroll view để vùng clip rộng bằng cả card, glow/lớp đáy neu không bị cắt ở mép.
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(26, compact ? 24 : 36, 26, 34),
          child: Column(
            children: [
              Text(
                widget.email,
                style: _OS.emailLabel,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              _PillField(
                hint: 'Nhập mã OTP',
                height: compact ? 48 : 52,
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
              const SizedBox(height: 22),

              _SubmitButton(
                isLoading: _isVerifying,
                onPressed: _submit,
                compact: compact,
              ),
              const SizedBox(height: 12),

              _ResendRow(
                isLoading: _isResending,
                cooldownRemaining: _cooldownRemaining,
                onResend: _resend,
              ),
              const SizedBox(height: 18),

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

    final topArea = AuthHeroHeader(
      title: 'Xác thực email',
      subtitle: 'Chúng tôi đã gửi mã OTP đến email bên dưới.\nVui lòng kiểm tra hộp thư và nhập mã.',
      compact: neuCompact(context),
    );

    return Scaffold(
      backgroundColor: BrandColors.top,
      body: AuthHeroBackground(
        child: SafeArea(
        child: _OtpLayoutShell(topArea: topArea, card: card),
        ),
        ),
    );
  }
}


class _OtpLayoutShell extends StatelessWidget {
  final Widget topArea;
  final Widget card;

  const _OtpLayoutShell({required this.topArea, required this.card});

  @override
  Widget build(BuildContext context) {
    // topArea chiếm chiều cao tự nhiên, card lấp phần còn lại qua Expanded.
    // Cuộn (khi cần) đã xử lý BÊN TRONG card (SingleChildScrollView bọc Column của Form) nên layout ở đây không đổi dù bàn phím đóng/mở.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [topArea, Expanded(child: card)],
    );
  }
}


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
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final double height;

  const _PillField({
    required this.hint,
    this.controller,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    return NeuTextField(
      hint: hint,
      height: height,
      controller: controller,
      validator: validator,
      textInputAction: textInputAction,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: _PillFieldStyles.input,
      hintStyle: _PillFieldStyles.hint,
      errorStyle: _PillFieldStyles.errorText,
    );
  }
}


class _SubmitButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPressed;
  final bool compact;

  const _SubmitButton({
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
      semanticLabel: 'Xác thực',
      child: Text('Xác thực', style: _OS.submitButton),
    );
  }
}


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
