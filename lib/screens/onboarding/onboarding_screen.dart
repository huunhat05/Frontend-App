import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/onboarding_provider.dart';
import '../../widgets/layout/auth_frame.dart';
import '../../widgets/neu/neu.dart';

// Static TextStyle cache — same rationale as login_screen.dart.
class _OS {
  static final splashLogo = GoogleFonts.balooBhai2(
    fontSize: 32, fontWeight: FontWeight.w700,
    color: Colors.black, letterSpacing: -0.32,
  );
  static final slideAppName = GoogleFonts.balooBhai2(
    fontSize: 40, fontWeight: FontWeight.w700,
    color: Colors.black, letterSpacing: -0.4, height: 1.1,
  );
  static final slideTitle = GoogleFonts.balooBhai2(
    fontSize: 24, fontWeight: FontWeight.w600,
    color: Colors.black, letterSpacing: -0.24, height: 1.25,
  );
  static final slideDesc = GoogleFonts.balooBhai2(
    fontSize: 13.5, fontWeight: FontWeight.w400,
    color: Colors.black87, letterSpacing: -0.14, height: 1.5,
  );
  static final navPillGradient = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w700,
    color: Colors.black, letterSpacing: -0.15,
  );
  static final navPillPlain = GoogleFonts.balooBhai2(
    fontSize: 15, fontWeight: FontWeight.w600,
    color: const Color(0xFF5A5A5A), letterSpacing: -0.15,
  );
}

// ── Slide data ────────────────────────────────────────────────────────────────
// Food-photo URLs from Figma (expire 7 days — replace with assets/images/)
class _Slide {
  final String title;
  final String description;
  final String bigCircleUrl;
  final String smallCircleUrl;
  final Color accentColor;

  const _Slide({
    required this.title,
    required this.description,
    required this.bigCircleUrl,
    required this.smallCircleUrl,
    required this.accentColor,
  });
}

const _kBigCircle1 =
    'https://www.figma.com/api/mcp/asset/87483bee-986c-47d4-a5ac-f31812fa519d';
const _kSmallCircle1 =
    'https://www.figma.com/api/mcp/asset/121029ce-0667-41ba-8160-0cd72fc4a4a3';
// Splash decorations
const _kSplashCircle =
    'https://www.figma.com/api/mcp/asset/e16c5846-5cdd-4240-a8f8-4b4dc69d9952';
const _kSplashEllipse3 =
    'https://www.figma.com/api/mcp/asset/cd74cc73-e857-4eb6-a2de-2c07fec9341f';
const _kSplashEllipse2 =
    'https://www.figma.com/api/mcp/asset/9233379f-f4f5-4ea2-be3b-262692f1996c';
const _kLogoUrl =
    'https://www.figma.com/api/mcp/asset/a958e68c-22fe-467d-90ee-2f35973a49fc';

const _slides = [
  _Slide(
    title: 'Xây dựng thói quen ăn uống\nlành mạnh hơn',
    description:
        'Chụp ảnh khẩu phần ăn để AI nhận diện thức ăn, tính toán calories, protein, carbs, fat tự động. Không cần nhập thủ công.',
    bigCircleUrl: _kBigCircle1,
    smallCircleUrl: _kSmallCircle1,
    accentColor: Color(0xFFE6D3F4),
  ),
  _Slide(
    title: 'Trợ lý sức khỏe AI',
    description:
        'Phân tích thói quen ăn uống. Đưa lời khuyên cá nhân hóa. Cảnh báo khi dinh dưỡng không cân bằng.',
    bigCircleUrl: _kBigCircle1,
    smallCircleUrl: _kSmallCircle1,
    accentColor: Color(0xFFCEE5FA),
  ),
  _Slide(
    title: '"Hôm nay ăn gì?"',
    description:
        'AI gợi ý thực đơn phù hợp dựa trên mục tiêu dinh dưỡng, sở thích, và xu hướng ăn của bạn.',
    bigCircleUrl: _kBigCircle1,
    smallCircleUrl: _kSmallCircle1,
    accentColor: Color(0xFFD4F4E6),
  ),
];

// ── Screen ─────────────────────────────────────────────────────────────────────

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  bool _splashDone = false;
  final _pageCtrl = PageController();
  int _current = 0;

  @override
  void initState() {
    super.initState();
    // Auto-dismiss splash after 2.2 s
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_current < _slides.length - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOut,
      );
    } else {
      ref.read(onboardingNotifierProvider.notifier).complete();
    }
  }

  void _back() {
    _pageCtrl.previousPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOut,
    );
  }

  void _skip() => ref.read(onboardingNotifierProvider.notifier).complete();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AuthFrame(
        cardColor: Colors.white,
        child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        switchInCurve: Curves.easeOut,
        child: _splashDone
            ? _SlidesView(
                key: const ValueKey('slides'),
                controller: _pageCtrl,
                current: _current,
                onPageChanged: (i) => setState(() => _current = i),
                onNext: _next,
                onBack: _back,
                onSkip: _skip,
              )
            : const _SplashView(key: ValueKey('splash')),
        ),
      ),
    );
  }
}

// ── Splash Screen ("màn hình chờ") ────────────────────────────────────────────

class _SplashView extends StatelessWidget {
  const _SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Top-right food circle (blueish)
          Positioned(
            top: size.height * 0.16,
            right: -size.width * 0.12,
            child: _FoodCircle(url: _kSplashEllipse3, diameter: 200),
          ),

          // Bottom-left food circle
          Positioned(
            bottom: size.height * 0.08,
            left: -size.width * 0.15,
            child: _FoodCircle(url: _kSplashEllipse2, diameter: 230, angle: -1.3),
          ),

          // Center-left food circle
          Positioned(
            top: size.height * 0.4,
            left: -size.width * 0.05,
            child: _FoodCircle(url: _kSplashCircle, diameter: 180, angle: 0.5),
          ),

          // Center logo circle
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 180,
                  height: 180,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEEEEEE),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text('Snaf', style: _OS.splashLogo),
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

class _FoodCircle extends StatelessWidget {
  final String url;
  final double diameter;
  final double angle;

  const _FoodCircle({
    required this.url,
    required this.diameter,
    this.angle = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => Container(
            width: diameter,
            height: diameter,
            color: const Color(0xFFEEEEEE),
          ),
        ),
      ),
    );
  }
}

// ── Slides wrapper ────────────────────────────────────────────────────────────

class _SlidesView extends StatelessWidget {
  final PageController controller;
  final int current;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const _SlidesView({
    super.key,
    required this.controller,
    required this.current,
    required this.onPageChanged,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // Logo
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CachedNetworkImage(
                imageUrl: _kLogoUrl,
                width: 52,
                errorWidget: (_, __, ___) =>
                    const SizedBox(width: 52, height: 34),
              ),
            ),
          ),

          // Slides
          Expanded(
            child: PageView.builder(
              controller: controller,
              onPageChanged: onPageChanged,
              itemCount: _slides.length,
              itemBuilder: (_, i) => _SlidePage(slide: _slides[i]),
            ),
          ),

          // Bottom nav
          _BottomNav(
            total: _slides.length,
            current: current,
            isFirst: current == 0,
            isLast: current == _slides.length - 1,
            onNext: onNext,
            onBack: onBack,
            onSkip: onSkip,
          ),
        ],
      ),
    );
  }
}

// ── Individual slide ──────────────────────────────────────────────────────────

class _SlidePage extends StatelessWidget {
  final _Slide slide;

  const _SlidePage({required this.slide});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ── Decorative circles (bottom half) ──────────────────────────────
        Positioned(
          right: -30,
          bottom: 30,
          child: ClipOval(
            child: CachedNetworkImage(
              imageUrl: slide.bigCircleUrl,
              width: 260,
              height: 260,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  color: slide.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: -40,
          bottom: 80,
          child: ClipOval(
            child: CachedNetworkImage(
              imageUrl: slide.smallCircleUrl,
              width: 170,
              height: 170,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  color: slide.accentColor.withOpacity(0.6),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),

        // ── Text content (upper) ──────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 20, 26, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // App name
              Text('Snaf', style: _OS.slideAppName),
              const SizedBox(height: 20),

              // Title
              Text(
                slide.title,
                textAlign: TextAlign.center,
                style: _OS.slideTitle,
              ),
              const SizedBox(height: 12),

              // Description
              Text(
                slide.description,
                textAlign: TextAlign.center,
                style: _OS.slideDesc,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Bottom navigation ─────────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final int total;
  final int current;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const _BottomNav({
    required this.total,
    required this.current,
    required this.isFirst,
    required this.isLast,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Lề ngang 40 → 28 để 2 pill neu (122) không chật ở 360w;
      // bottom 36 → 32 vì pill đã chừa 4px lớp đáy.
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
      child: Column(
        children: [
          // Dot indicators
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(total, (i) {
              final active = i == current;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 20 : 7,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? Colors.black.withOpacity(0.75)
                      : Colors.black.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),

          // Buttons row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Bỏ qua / Quay lại
              _NavPill(
                label: isFirst ? 'Bỏ qua' : 'Quay lại',
                onPressed: isFirst ? onSkip : onBack,
                isGradient: false,
                showBackArrow: !isFirst,
              ),
              // Right: Tiếp tục / Hoàn thành
              _NavPill(
                label: isLast ? 'Hoàn thành' : 'Tiếp tục',
                onPressed: onNext,
                isGradient: true,
                showNextArrow: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavPill extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isGradient;
  final bool showBackArrow;
  final bool showNextArrow;

  const _NavPill({
    required this.label,
    required this.onPressed,
    required this.isGradient,
    this.showBackArrow = false,
    this.showNextArrow = false,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = isGradient ? _OS.navPillGradient : _OS.navPillPlain;
    final fg = isGradient ? Colors.black : const Color(0xFF5A5A5A);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showBackArrow) ...[
          Icon(Icons.arrow_back_ios_new_rounded, size: 13, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            style: textStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (showNextArrow) ...[
          const SizedBox(width: 4),
          Icon(Icons.arrow_forward_ios_rounded, size: 13, color: fg),
        ],
      ],
    );

    // Neu pill: gradient (giữ tone E6D3F4→CEE5FA) cho nút chính,
    // trắng neu chữ xám cho nút phụ. Nút < 48 → depth M (4).
    return NeuButton(
      onPressed: onPressed,
      width: 122,
      height: 42,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      // Lệch spec (mainWhite → authWhite): trên nền trắng, lớp đáy EAE4F5
      // của mainWhite gần như vô hình → nút trông phẳng.
      tone: isGradient ? NeuTones.onboardingCta : NeuTones.authWhite,
      child: content,
    );
  }
}
