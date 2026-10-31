import 'package:flutter/material.dart';

import './app_colors.dart';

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

  const NeuTone({required this.base, this.onColor = AppColors.textPrimary});
}

abstract final class NeuTones {
  // ── Nền cơ sở dùng chung ──────────────────────────────────────────────
  /// Nền chính (home/stats/camera/profile/messages...).
  static const mainWhite = NeuTone(base: AppColors.neuBase);

  /// Nền sheet auth (welcome/login/signup/otp/forgot/reset).
  static const authWhite = NeuTone(base: AppColors.neuAuthBase);

  // ── CTA nổi bật (tím nhạt, KHÔNG phải tím đậm 5826A8 đặc) ──────────────
  // Đậm hơn nền một bậc rõ (L≈84% so với nền 96%): nhạt hơn nữa thì nút gần
  // như trắng, cộng bóng sáng neu → chói trên màn điện thoại.
  static const authPurple =
      NeuTone(base: AppColors.neuCtaBase, onColor: AppColors.violetInk);
  static const welcomeCta =
      NeuTone(base: AppColors.neuCtaBase, onColor: AppColors.violetInk);
  static const onboardingCta =
      NeuTone(base: AppColors.neuCtaBase, onColor: AppColors.violetInk);
  static const violetPink =
      NeuTone(base: AppColors.neuCtaBase, onColor: AppColors.violetInk);

  /// Nút phụ ("Gợi ý khác", "Chụp lại"...): xám tím, đậm hơn nền một bậc để
  /// vẫn đọc ra là nút mà không trắng chói như [mainWhite].
  static const secondaryButton = NeuTone(base: AppColors.neuSecondaryBase);

  // ── Pill / chip / card phẳng theo nền ──────────────────────────────────
  static const pastelPill = NeuTone(base: AppColors.neuBase);
  static const lavenderCard = NeuTone(base: AppColors.neuLavenderCard);
  static const dayChip = NeuTone(base: AppColors.neuBase);

  /// Trạng thái chọn (chip/thumb) — điểm nhấn chỉ ở chữ/icon.
  static const violet =
      NeuTone(base: AppColors.neuVioletBase, onColor: AppColors.violetInk);
  static const mauve =
      NeuTone(base: AppColors.neuMauveBase, onColor: AppColors.violetInk);

  static const primary =
      NeuTone(base: AppColors.neuPrimaryBase, onColor: AppColors.gradientBegin);
  static const primarySoft =
      NeuTone(base: AppColors.neuPrimarySoftBase, onColor: AppColors.gradientBegin);

  static const error =
      NeuTone(base: AppColors.neuErrorBase, onColor: AppColors.errorInk);
  static const errorSoft =
      NeuTone(base: AppColors.neuErrorSoftBase, onColor: AppColors.errorInk);
  static const success =
      NeuTone(base: AppColors.neuSuccessBase, onColor: AppColors.successInk);
  static const warning =
      NeuTone(base: AppColors.neuWarningBase, onColor: AppColors.warningInk);
  static const warningSoft =
      NeuTone(base: AppColors.neuWarningSoftBase, onColor: AppColors.warningInk);

  static const navFab = NeuTone(base: AppColors.neuBase);

  static const disabled =
      NeuTone(base: AppColors.neuDisabledBase, onColor: AppColors.disabledInk);
}

abstract final class NeuColors {
  static const hint = AppColors.authHint;
  static const errorRing = AppColors.errorInk;
  static const focusAuth = AppColors.violetInk;
  static const focusMain = AppColors.violetFocus;

  /// Nền sheet auth — phẳng, KHÔNG gradient 2 màu tương phản như bản cũ.
  static const authSheetBg = AppColors.neuAuthBase;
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
      color: AppColors.authSheetShadow,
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
