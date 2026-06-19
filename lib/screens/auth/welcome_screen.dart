import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/navigation_types.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  // Figma-hosted assets expire after 7 days.
  // Download and place them in assets/images/ for production:
  //   assets/images/welcome_bg.jpg  ← Rectangle4 (food photo)
  //   assets/images/welcome_logo.png ← Group27 (app logo)
  static const _bgUrl =
      'https://www.figma.com/api/mcp/asset/ffba97be-b8a2-43a5-9504-abb7e094348a';
  static const _logoUrl =
      'https://www.figma.com/api/mcp/asset/bdfea14e-cbdd-436c-9ffb-01cb364c449b';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background photo ──────────────────────────────────────────
          CachedNetworkImage(
            imageUrl: _bgUrl,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            placeholder: (_, __) =>
                const ColoredBox(color: Color(0xFFE8D5C4)),
            errorWidget: (_, __, ___) =>
                const ColoredBox(color: Color(0xFFE8D5C4)),
          ),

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
                    colors: [Colors.transparent, Colors.white],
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
                // App logo (top-left)
                Padding(
                  padding: const EdgeInsets.only(left: 26, top: 12),
                  child: CachedNetworkImage(
                    imageUrl: _logoUrl,
                    width: 54,
                    errorWidget: (_, __, ___) =>
                        const SizedBox(width: 54, height: 36),
                  ),
                ),

                const Spacer(),

                // ── Bottom card area ──────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        'Chào mừng !',
                        style: GoogleFonts.balooBhai2(
                          fontSize: 42,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF020202),
                          letterSpacing: -0.42,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Subtitle
                      Text(
                        'Hãy tạo tài khoản mới \n'
                        'hoặc đăng nhập để bắt đầu ngay bây giờ!',
                        style: GoogleFonts.balooBhai2(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.black,
                          letterSpacing: -0.17,
                          height: 1.55,
                        ),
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
    );
  }
}

// ── Gradient "Bắt đầu" button ─────────────────────────────────────────────────

class _GradientCta extends StatelessWidget {
  final VoidCallback onPressed;
  const _GradientCta({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            // lavender → baby-blue  (matches Figma)
            colors: [Color(0xFFEACFF2), Color(0xFFCBE8FB)],
          ),
          borderRadius: BorderRadius.circular(58),
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(58),
            ),
          ),
          child: Text(
            'Bắt đầu',
            style: GoogleFonts.balooBhai2(
              fontSize: 20,
              fontWeight: FontWeight.w400,
              color: Colors.black,
              letterSpacing: -0.21,
            ),
          ),
        ),
      ),
    );
  }
}
