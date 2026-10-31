import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

/// Màu nền gradient của logo (đầu/cuối), dùng lại cho các mảng thương hiệu.
abstract final class BrandColors {
  static const top = AppColors.logoTop;
  static const bottom = AppColors.logoBottom;
  static const deep = AppColors.gradientEnd;

  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, bottom],
  );
}

/// Logo app (assets/images/app_logo.png) bo góc kiểu app icon.
class AppLogo extends StatelessWidget {
  final double size;

  /// Mặc định bo theo tỉ lệ app icon (~22% cạnh).
  final double? radius;
  final bool shadow;

  const AppLogo({super.key, this.size = 48, this.radius, this.shadow = true});

  static const asset = 'assets/images/app_logo.png';
  static const markWhite = 'assets/images/logo_mark_white.png';

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? size * 0.24);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: BrandColors.top.withValues(alpha: 0.30),
                  offset: Offset(0, size * 0.12),
                  blurRadius: size * 0.32,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// Chữ "Snaf" đi kèm logo: Fredoka đậm (tròn, hợp nét logo) tô gradient
/// cùng tông logo nhưng đậm hơn để nổi trên nền sáng.
class BrandWordmark extends StatelessWidget {
  final double size;

  const BrandWordmark({super.key, this.size = 46});

  static const _gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.logoGradientStart, AppColors.logoGradientMid, AppColors.logoGradientEnd],
  );

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => _gradient.createShader(r),
      child: Text(
        'Snaf',
        style: GoogleFonts.fredoka(
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.1,
          color: Colors.white,
        ),
      ),
    );
  }
}
