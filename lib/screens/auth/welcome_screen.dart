import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/navigation_types.dart';
import '../../widgets/brand/app_logo.dart';
import '../../widgets/brand/brand_backdrop.dart';
import '../../widgets/layout/auth_frame.dart';
import '../../widgets/neu/neu.dart';

// Static TextStyle cache — same rationale as login_screen.dart.
class _WS {
  static final title = GoogleFonts.balooBhai2(
    fontSize: 42,
    fontWeight: FontWeight.w400,
    color: const Color(0xFF020202),
    letterSpacing: -0.42,
    height: 1.1,
  );
  static final subtitle = GoogleFonts.balooBhai2(
    fontSize: 16.5,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    letterSpacing: -0.17,
    height: 1.55,
  );
  static final ctaButton = GoogleFonts.balooBhai2(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Colors.black,
    letterSpacing: -0.21,
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AuthFrame(
        cardColor: Colors.white,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Nền thương hiệu: gradient logo + logo trắng ──────────────
            const _BrandHero(),

            // ── White gradient overlay (bottom ~55 %) ─────────────────────
            const Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: 0.56,
                widthFactor: 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.50],
                      colors: [Color(0x00FFFFFF), Colors.white],
                    ),
                  ),
                ),
              ),
            ),

            // ── Foreground content ────────────────────────────────────────
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),

                  // ── Bottom card area ──────────────────────────────────
                  Padding(
                    // Bottom 44 → 38: CTA đã tự chừa 6px cho lớp đáy neu.
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 38),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title
                        Text('Chào mừng !', style: _WS.title),
                        const SizedBox(height: 2),
                        // Subtitle
                        Text(
                          'Hãy tạo tài khoản mới \n'
                          'hoặc đăng nhập để bắt đầu ngay bây giờ!',
                          style: _WS.subtitle,
                        ),
                        const SizedBox(height: 28),
                        // CTA button
                        _GradientCta(
                          onPressed: () => context.go(AppRoutes.authLogin),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Hero thương hiệu (thay ảnh Figma đã hết hạn) ──────────────────────────────

class _BrandHero extends StatelessWidget {
  const _BrandHero();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: BrandColors.gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const SparkleField(color: Colors.white, opacity: 0.55),
          Align(
            alignment: const Alignment(0, -0.5),
            child: FractionallySizedBox(
              widthFactor: 0.42,
              child: Image.asset(
                AppLogo.markWhite,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Gradient "Bắt đầu" button ─────────────────────────────────────────────────

class _GradientCta extends StatelessWidget {
  final VoidCallback onPressed;
  const _GradientCta({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    // Neu CTA: giữ gradient lavender → baby-blue (Figma), thêm lớp đáy +
    // glow cùng tông, nhấn = lún.
    return NeuButton(
      onPressed: onPressed,
      tone: NeuTones.welcomeCta,
      height: neuCompact(context) ? 50 : 54,
      spinnerColor: Colors.black,
      child: Text('Bắt đầu', style: _WS.ctaButton),
    );
  }
}
