import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../utils/responsive.dart';
import '../neu/neu.dart';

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
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F2F8), Color(0xFFEEE6F6), Color(0xFFE3E1FA)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final cardH = math.min(
            _cardMaxHeight,
            math.max(_cardMinHeight, c.maxHeight - 48),
          );
          final cardW = math.min(cardWidth, c.maxWidth - 32);
          final card = _buildCard(mq, cardW, math.min(cardH, c.maxHeight));

          if (context.isDesktop) {
            return Row(
              children: [
                const Expanded(child: _BrandPanel()),
                Expanded(child: Center(child: card)),
              ],
            );
          }
          return Center(child: card);
        },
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
            color: Color(0x40C9BEDD),
            offset: Offset(0, 16),
            blurRadius: 40,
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

/// Panel thương hiệu bên trái của layout desktop.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _features = [
    (Icons.camera_alt_rounded, 'Chụp món ăn, AI phân tích dinh dưỡng ngay'),
    (Icons.pie_chart_rounded, 'Theo dõi calo và macro mỗi ngày'),
    (Icons.chat_bubble_rounded, 'AI Coach đồng hành cùng chế độ ăn của bạn'),
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  NeuSurface(
                    tone: NeuTones.violet,
                    radius: 20,
                    depth: NeuDepth.m,
                    width: 60,
                    height: 60,
                    child: Center(
                      child: Text(
                        'S',
                        style: GoogleFonts.baloo2(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: NeuTones.violet.onColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'Snaf',
                    style: GoogleFonts.balooBhai2(
                      fontSize: 48,
                      color: const Color(0xFF020202),
                      height: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'Ăn uống thông minh hơn mỗi ngày',
                style: GoogleFonts.baloo2(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111827),
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 32),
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
                      child: Text(
                        f.$2,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          color: const Color(0xFF4B5563),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
