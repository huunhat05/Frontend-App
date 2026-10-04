import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/responsive.dart';
import '../brand/app_logo.dart';
import '../brand/brand_backdrop.dart';
import '../brand/particle_field.dart';
import '../neu/neu.dart';
import 'mouse_parallax.dart';

/// Khung bao các màn auth (welcome/login/signup/otp/forgot/reset).
///
/// - Mobile (< 600): trả về [child] nguyên vẹn — UI không đổi.
/// - Tablet (600–1023): card bo góc căn giữa trên nền pastel.
/// - Desktop (>= 1024): split layout — panel thương hiệu bên trái, card auth
///   bên phải.
///
/// [child] là layout mobile hiện có. MediaQuery được ghi đè theo kích thước
/// card để các shell dùng `mq.size.height` (minHeight, IntrinsicHeight...) vẫn
/// tính đúng thay vì theo cả cửa sổ trình duyệt.
class AuthFrame extends StatelessWidget {
  final Widget child;

  /// Màu nền của card (khớp `backgroundColor` của Scaffold auth gốc).
  final Color cardColor;

  const AuthFrame({
    super.key,
    required this.child,
    this.cardColor = const Color(0xFFF9FFE3),
  });

  static const double cardWidth = 480;
  static const double _cardMaxHeight = 800;
  static const double _cardMinHeight = 600;

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return child;

    final mq = MediaQuery.of(context);
    // Card form không gắn ParallaxLayer: đứng yên để gõ phím không bị rung.
    return MouseParallax(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(child: BrandBackdrop()),
          LayoutBuilder(
            builder: (context, c) {
              final cardH = math.min(
                _cardMaxHeight,
                math.max(_cardMinHeight, c.maxHeight - 48),
              );
              final cardW = math.min(cardWidth, c.maxWidth - 32);
              final card = _buildCard(mq, cardW, math.min(cardH, c.maxHeight));

              if (context.isDesktop) {
                final gutter = c.maxWidth >= 1440 ? 96.0 : 48.0;
                return Row(
                  children: [
                    const Expanded(child: _BrandPanel()),
                    Padding(
                      padding: EdgeInsets.only(right: gutter, left: 16),
                      child: Center(child: card),
                    ),
                  ],
                );
              }
              return Center(child: card);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCard(MediaQueryData mq, double w, double h) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        boxShadow: const [
          BoxShadow(
            color: Color(0x388B6FD0),
            offset: Offset(0, 24),
            blurRadius: 60,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: ColoredBox(
          color: cardColor,
          child: MediaQuery(
            data: mq.copyWith(
              size: Size(w, h),
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Panel thương hiệu bên trái của layout desktop: giới thiệu + minh hoạ dạng
/// các thẻ nổi (chỉ hiện khi đủ rộng/cao).
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Màn ~1440–1600px (hoặc zoom trình duyệt) vẫn hiện minh hoạ, thu nhỏ
      // vừa khung bằng FittedBox thay vì ẩn đi.
      final showPreview = c.maxWidth >= 820 && c.maxHeight >= 600;
      final content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: const ParallaxLayer(depth: 6, child: _BrandIntro()),
          ),
          if (showPreview) ...[
            const SizedBox(width: 64),
            const _PreviewCollage(),
          ],
        ],
      );
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
          child: showPreview
              ? FittedBox(fit: BoxFit.scaleDown, child: content)
              : content,
        ),
      );
    });
  }
}

class _BrandIntro extends StatelessWidget {
  const _BrandIntro();

  static const _features = [
    (
      Icons.camera_alt_rounded,
      'Chụp món ăn',
      'AI nhận diện và phân tích dinh dưỡng ngay',
    ),
    (
      Icons.pie_chart_rounded,
      'Theo dõi mỗi ngày',
      'Calo, đạm, carb, béo trong một màn hình',
    ),
    (
      Icons.chat_bubble_rounded,
      'AI Coach',
      'Gợi ý bữa ăn hợp với mục tiêu của bạn',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final headline = GoogleFonts.baloo2(
      fontSize: 40,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF111827),
      height: 1.15,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            AppLogo(size: 60),
            SizedBox(width: 16),
            BrandWordmark(size: 48),
          ],
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0x337C3AED)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 16, color: BrandColors.deep),
              const SizedBox(width: 6),
              Text(
                'Trợ lý dinh dưỡng AI',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.deep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Ăn uống', style: headline),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Color(0xFF9B4FD3), Color(0xFF6F86F2)],
          ).createShader(r),
          child: Text('thông minh hơn', style: headline),
        ),
        Text('mỗi ngày', style: headline),
        const SizedBox(height: 14),
        Text(
          'Chụp một tấm ảnh, Snaf lo phần còn lại: tính calo, cân macro và '
          'nhắc bạn đi đúng hướng.',
          style: GoogleFonts.inter(
            fontSize: 15.5,
            color: const Color(0xFF4B5563),
            height: 1.55,
          ),
        ),
        const SizedBox(height: 28),
        for (final f in _features) ...[
          Row(
            children: [
              NeuSurface(
                tone: NeuTones.mainWhite,
                radius: 16,
                depth: NeuDepth.s,
                width: 48,
                height: 48,
                child: Icon(f.$1, color: NeuTones.violet.onColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.$2,
                        style: _label(15,
                            weight: FontWeight.w600,
                            color: const Color(0xFF1F2937))),
                    const SizedBox(height: 2),
                    Text(f.$3, style: _label(13.5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 8),
        const Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            _TrustItem(Icons.check_circle_rounded, 'Miễn phí để bắt đầu'),
            _TrustItem(Icons.lock_rounded, 'Dữ liệu được bảo mật'),
          ],
        ),
      ],
    );
  }
}

class _TrustItem extends StatelessWidget {
  final IconData icon;
  final String label;
  const _TrustItem(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF10B981)),
        const SizedBox(width: 6),
        Text(label, style: _label(13, color: const Color(0xFF4B5563))),
      ],
    );
  }
}

TextStyle _label(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = const Color(0xFF6B7280),
}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

// ── Minh hoạ: các thẻ nổi mô phỏng màn trong app ─────────────────────────────

class _PreviewCollage extends StatelessWidget {
  const _PreviewCollage();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 370,
      height: 470,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Logo lớn nghiêng phía sau làm điểm nhấn.
          // Mỗi thẻ một độ sâu: logo phía sau đi ngược chiều, thẻ phía trước
          // đi nhiều hơn → tạo chiều sâu khi rê chuột.
          Positioned(
            right: -6,
            top: 70,
            child: ParallaxLayer(
              depth: -16,
              child: IdleFloat(
                phase: 0.5,
                amplitude: 8,
                period: const Duration(milliseconds: 5200),
                child: Transform.rotate(
                  angle: 0.12,
                  child: const AppLogo(size: 150),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: ParallaxLayer(
              depth: 20,
              child: IdleFloat(
                child:
                    Transform.rotate(angle: -0.04, child: const _CalorieCard()),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 240,
            child: ParallaxLayer(
              depth: 32,
              child: IdleFloat(
                phase: 0.33,
                period: const Duration(milliseconds: 4800),
                child: Transform.rotate(angle: 0.03, child: const _MealCard()),
              ),
            ),
          ),
          const Positioned(
            left: 6,
            bottom: 0,
            child: ParallaxLayer(
              depth: 26,
              child: IdleFloat(
                phase: 0.7,
                amplitude: 5,
                period: Duration(milliseconds: 3800),
                child: _CoachBubble(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatCard extends StatelessWidget {
  final double width;
  final Widget child;
  const _FloatCard({required this.width, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E6D4FC2),
            offset: Offset(0, 18),
            blurRadius: 40,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _CalorieCard extends StatelessWidget {
  const _CalorieCard();

  static const _macros = [
    ('Đạm', 0.72, Color(0xFF8B5CF6)),
    ('Carb', 0.58, Color(0xFF60A5FA)),
    ('Béo', 0.41, Color(0xFFF59E0B)),
  ];

  @override
  Widget build(BuildContext context) {
    const dark = Color(0xFF111827);
    return _FloatCard(
      width: 290,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: CustomPaint(
              painter: const _RingPainter(0.72),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('1.450',
                        style:
                            _label(18, weight: FontWeight.w700, color: dark)),
                    Text('/ 2.000 kcal', style: _label(10)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hôm nay',
                    style: _label(14, weight: FontWeight.w700, color: dark)),
                const SizedBox(height: 8),
                for (final m in _macros) ...[
                  Row(
                    children: [
                      SizedBox(width: 34, child: Text(m.$1, style: _label(11))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: m.$2,
                            minHeight: 6,
                            color: m.$3,
                            backgroundColor: m.$3.withValues(alpha: 0.15),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  const _RingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0xFFEDE7F8),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [BrandColors.top, Color(0xFF7D93F5)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

class _MealCard extends StatelessWidget {
  const _MealCard();

  @override
  Widget build(BuildContext context) {
    return _FloatCard(
      width: 270,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [Color(0xFFFFE4C7), Color(0xFFFFC9A8)],
              ),
            ),
            child: const Icon(Icons.ramen_dining_rounded,
                color: Color(0xFFD9733A), size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Phở bò',
                    style: _label(15,
                        weight: FontWeight.w700,
                        color: const Color(0xFF111827))),
                const SizedBox(height: 2),
                Text('452 kcal · 28g đạm', style: _label(12)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        size: 13, color: BrandColors.deep),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text('AI nhận diện 98%',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _label(11,
                              weight: FontWeight.w600,
                              color: BrandColors.deep)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoachBubble extends StatelessWidget {
  const _CoachBubble();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const AppLogo(size: 40, shadow: false),
        const SizedBox(width: 10),
        Container(
          width: 250,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFA15CDA), Color(0xFF8C8EF0)],
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
              bottomLeft: Radius.circular(6),
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x406D4FC2),
                offset: Offset(0, 14),
                blurRadius: 30,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('AI Coach',
                  style: _label(11,
                      weight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 4),
              Text(
                'Trưa nay đủ đạm rồi! Tối thêm một phần rau xanh là đẹp.',
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: Colors.white,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
