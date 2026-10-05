import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../brand/app_logo.dart';
import '../brand/brand_backdrop.dart';

/// Nền gradient thương hiệu cho các màn auth dạng "header + sheet form":
/// gradient logo, sao 4 cánh, chữ S trắng mờ làm hoạ tiết ở góc phải.
/// Sheet form phía dưới tự phủ lên phần nền còn lại.
class AuthHeroBackground extends StatelessWidget {
  final Widget child;

  const AuthHeroBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: BrandColors.gradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const SparkleField(color: Colors.white, opacity: 0.5),
            Positioned(
              right: -36,
              top: 24,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.12,
                  child: Transform.rotate(
                    angle: 0.18,
                    child: Image.asset(AppLogo.markWhite, width: 170),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Phần đầu căn giữa: logo trắng + tiêu đề + mô tả, chữ trắng trên nền
/// [AuthHeroBackground].
class AuthHeroHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool compact;

  const AuthHeroHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.compact = false,
  });

  static final _title = GoogleFonts.balooBhai2(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: -0.3,
    height: 1.1,
  );
  static final _titleCompact = _title.copyWith(fontSize: 28);
  static final _subtitle = GoogleFonts.balooBhai2(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: Colors.white.withValues(alpha: 0.88),
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.fromLTRB(26, compact ? 14 : 28, 26, compact ? 20 : 30),
      child: Column(
        children: [
          Image.asset(
            AppLogo.markWhite,
            height: compact ? 54 : 70,
            filterQuality: FilterQuality.medium,
          ),
          SizedBox(height: compact ? 10 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: compact ? _titleCompact : _title,
          ),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: _subtitle),
        ],
      ),
    );
  }
}
