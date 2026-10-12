import 'package:flutter/material.dart';

/// Neumorphism (soft UI) design tokens.
///
/// Nguyên tắc: MỘT màu nền cơ sở gần như đồng nhất trên toàn app — mọi khối
/// (card/nút/input/nav) chỉ "nổi" hay "chìm" khỏi CHÍNH mặt phẳng đó nhờ 2
/// bóng đối xứng cùng-sắc-nền (sáng trên-trái, tối dưới-phải khi raised;
/// đảo chỗ + nằm trong khối khi inset/pressed). Không gradient nhiều màu,
/// không viền, không glow màu sắc khác nền.
///
/// [NeuTone.base] là màu duy nhất của khối; [NeuTone.onColor] là màu
/// chữ/icon dùng phía trên (điểm nhấn thương hiệu được phép nằm ở TEXT/ICON,
/// không phải ở nền khối lớn).
@immutable
class NeuTone {
  final Color base;
  final Color onColor;

  const NeuTone({required this.base, this.onColor = const Color(0xFF111827)});
}

abstract final class NeuTones {
  // ── Nền cơ sở dùng chung ──────────────────────────────────────────────
  /// Nền chính (home/stats/camera/profile/messages...).
  static const mainWhite = NeuTone(base: Color(0xFFF4F2F8));

  /// Nền sheet auth (welcome/login/signup/otp/forgot/reset).
  static const authWhite = NeuTone(base: Color(0xFFEEE6F6));

  // ── CTA nổi bật (tím nhạt, KHÔNG phải tím đậm 5826A8 đặc) ──────────────
  // Đậm hơn nền một bậc rõ (L≈84% so với nền 96%): nhạt hơn nữa thì nút gần
  // như trắng, cộng bóng sáng neu → chói trên màn điện thoại.
  static const authPurple =
      NeuTone(base: Color(0xFFD3C0EC), onColor: Color(0xFF5826A8));
  static const welcomeCta =
      NeuTone(base: Color(0xFFD3C0EC), onColor: Color(0xFF5826A8));
  static const onboardingCta =
      NeuTone(base: Color(0xFFD3C0EC), onColor: Color(0xFF5826A8));
  static const violetPink =
      NeuTone(base: Color(0xFFD3C0EC), onColor: Color(0xFF5826A8));

  /// Nút phụ ("Gợi ý khác", "Chụp lại"...): xám tím, đậm hơn nền một bậc để
  /// vẫn đọc ra là nút mà không trắng chói như [mainWhite].
  static const secondaryButton = NeuTone(base: Color(0xFFE3DDEE));

  // ── Pill / chip / card phẳng theo nền ──────────────────────────────────
  static const pastelPill = NeuTone(base: Color(0xFFF4F2F8));
  static const lavenderCard = NeuTone(base: Color(0xFFF1ECF8));
  static const dayChip = NeuTone(base: Color(0xFFF4F2F8));

  /// Trạng thái chọn (chip/thumb) — điểm nhấn chỉ ở chữ/icon.
  static const violet =
      NeuTone(base: Color(0xFFC9B3E6), onColor: Color(0xFF5826A8));
  static const mauve =
      NeuTone(base: Color(0xFFEDE7F4), onColor: Color(0xFF5826A8));

  static const primary =
      NeuTone(base: Color(0xFFD0CDF4), onColor: Color(0xFF4F46E5));
  static const primarySoft =
      NeuTone(base: Color(0xFFE7E5FA), onColor: Color(0xFF4F46E5));

  static const error =
      NeuTone(base: Color(0xFFEDBBBB), onColor: Color(0xFFB91C1C));
  static const errorSoft =
      NeuTone(base: Color(0xFFF8E4E4), onColor: Color(0xFFB91C1C));
  static const success =
      NeuTone(base: Color(0xFFBFE3D2), onColor: Color(0xFF0A8A60));
  static const warning =
      NeuTone(base: Color(0xFFEEDDB2), onColor: Color(0xFF92650A));
  static const warningSoft =
      NeuTone(base: Color(0xFFF7EFDD), onColor: Color(0xFF92650A));

  static const navFab = NeuTone(base: Color(0xFFF4F2F8));

  static const disabled =
      NeuTone(base: Color(0xFFEDEAF2), onColor: Color(0xFF9C93AE));
}

abstract final class NeuColors {
  static const hint = Color(0xFF7A7A7A);
  static const errorRing = Color(0xFFB91C1C);
  static const focusAuth = Color(0xFF5826A8);
  static const focusMain = Color(0xFF7B5EA7);

  /// Nền sheet auth — phẳng, KHÔNG gradient 2 màu tương phản như bản cũ.
  static const authSheetBg = Color(0xFFEEE6F6);
}

abstract final class NeuRadius {
  static const card = 28.0;
  static const listItem = 24.0;
  static const tag = 14.0;
  static const authSheet = 74.0;
}

/// Độ "nổi" (biên độ bóng), không phải lớp đáy chiếm layout như bản clay.
abstract final class NeuDepth {
  static const l = 6.0;
  static const m = 4.0;
  static const s = 3.0;
  static const pressed = 1.0;
}

abstract final class NeuShadows {
  /// Bóng hắt nhẹ phía trên sheet auth — cùng sắc nền, không viền cứng.
  static const authSheet = [
    BoxShadow(
      color: Color(0x2AC9BEDD),
      offset: Offset(0, -6),
      blurRadius: 20,
      spreadRadius: -4,
    ),
  ];
}

/// Màn hình thấp (vd 360x640) → giảm kích thước.
bool neuCompact(BuildContext context) =>
    MediaQuery.sizeOf(context).height < 700;

/// Tính bóng sáng/tối từ [base] theo HSL — giữ đúng hue/saturation, chỉ đổi
/// lightness: sáng +9%, tối -13%. Dùng cho mọi khối neu (raised & inset).
class NeuShadowPair {
  final Color light;
  final Color dark;
  const NeuShadowPair({required this.light, required this.dark});

  factory NeuShadowPair.fromBase(Color base) {
    final hsl = HSLColor.fromColor(base);
    final light = hsl
        .withLightness((hsl.lightness + 0.09).clamp(0.0, 1.0))
        .toColor();
    final dark = hsl
        .withLightness((hsl.lightness - 0.13).clamp(0.0, 1.0))
        .toColor();
    return NeuShadowPair(light: light, dark: dark);
  }
}

/// Style vẽ khối neu: [NeuSurfaceStyle.fromBase] tự tính bóng sáng/tối.
@immutable
class NeuSurfaceStyle {
  final Color base;
  final Color light;
  final Color dark;

  const NeuSurfaceStyle({
    required this.base,
    required this.light,
    required this.dark,
  });

  factory NeuSurfaceStyle.fromBase(Color base) {
    final p = NeuShadowPair.fromBase(base);
    return NeuSurfaceStyle(base: base, light: p.light, dark: p.dark);
  }

  factory NeuSurfaceStyle.fromTone(NeuTone t) => NeuSurfaceStyle.fromBase(t.base);
}

/// Decoration phẳng (không animation nhấn) cho khối neu raised — dùng khi
/// cần một BoxDecoration đơn giản (icon box tĩnh, notch nav...).
///
/// Vẫn chỉ vẽ MÀU (fill flat); bóng 2 chiều do [NeuSurfacePainter] vẽ khi
/// dùng qua widget NeuSurface/NeuCard. Hàm này giữ lại `g`/`card` chỉ để
/// tương thích chữ ký gọi cũ — không còn ý nghĩa (không dùng gradient nữa).
BoxDecoration neuDeco(
  NeuTone t, {
  required double r,
  double d = NeuDepth.l,
  Gradient? g,
  bool card = false,
  bool glow = true,
}) {
  return BoxDecoration(
    color: t.base,
    borderRadius: BorderRadius.circular(r),
  );
}

/// (Đã bỏ) Vệt gloss — không còn dùng trong neumorphism. Giữ chữ ký cho các
/// lời gọi cũ vẫn biên dịch.
Widget neuGloss({
  double w = 44,
  double h = 8,
  Alignment alignment = const Alignment(-.6, -.72),
}) {
  return const Positioned.fill(child: SizedBox.shrink());
}
