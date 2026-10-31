import 'package:flutter/material.dart';

abstract final class AppColors {
  // Thương hiệu
  static const primary = Color(0xFF4F46E5);
  static const primaryLight = Color(0xFFEEF2FF);
  static const primaryDark = Color(0xFF3730A3);
  static const secondary = Color(0xFF7C3AED);

  // Gradient thương hiệu
  static const gradientBegin = primary;
  static const gradientEnd = secondary;
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientBegin, gradientEnd],
  );

  // Màu trạng thái
  static const success = Color(0xFF10B981);
  static const successLight = Color(0xFFD1FAE5);
  static const error = Color(0xFFEF4444);
  static const errorLight = Color(0xFFFEE2E2);
  static const warning = Color(0xFFF59E0B);
  static const warningLight = Color(0xFFFEF3C7);

  // Màu trung tính: chữ, viền, nền
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textHint = Color(0xFF9CA3AF);
  static const border = Color(0xFFE5E7EB);
  static const divider = Color(0xFFF3F4F6);
  static const surface = Color(0xFFF9FAFB);
  static const background = Color(0xFFFFFFFF);

  // Lớp phủ
  static const overlay = Color(0x80000000);

  // Neutrals: ink, xám lạnh và xám thuần
  static const ink = Color(0xFF1F2937);
  static const inkSoft = Color(0xFF374151);
  static const textSubtle = Color(0xFF4B5563);
  static const gray300 = Color(0xFFD1D5DB);
  static const inputHint = Color(0xFFB8BEC8);
  static const grayDot = Color(0xFFC4C4CF);
  static const nearBlack = Color(0xFF020202);
  static const grayDark = Color(0xFF5A5A5A);
  static const authHint = Color(0xFF7A7A7A);
  static const grayMid = Color(0xFF808080);
  static const grayLight = Color(0xFF9A9A9A);
  static const grayPale = Color(0xFFEEEEEE);

  // Semantic: ink đậm của trạng thái (chữ/icon trên nền nhạt)
  static const errorInk = Color(0xFFB91C1C);
  static const successInk = Color(0xFF0A8A60);
  static const warningInk = Color(0xFF92650A);

  // Palette: green / teal / emerald
  static const teal600 = Color(0xFF0D9488);
  static const teal700 = Color(0xFF0F766E);
  static const green700 = Color(0xFF15803D);
  static const green600 = Color(0xFF16A34A);
  static const green500 = Color(0xFF22C55E);
  static const emerald600 = Color(0xFF059669);
  static const emerald400 = Color(0xFF34D399);
  static const emerald300 = Color(0xFF6EE7B7);
  static const emerald200 = Color(0xFFA7F3D0);

  // Palette: sky / cyan / indigo
  static const sky600 = Color(0xFF0284C7);
  static const sky400 = Color(0xFF38BDF8);
  static const cyan300 = Color(0xFF67E8F9);
  static const indigo400 = Color(0xFF818CF8);

  // Palette: violet / purple / fuchsia
  static const violet700 = Color(0xFF6D28D9);
  static const violet500 = Color(0xFF8B5CF6);
  static const violet400 = Color(0xFFA78BFA);
  static const purple600 = Color(0xFF9333EA);
  static const purple200 = Color(0xFFE9D5FF);
  static const fuchsia300 = Color(0xFFF0ABFC);

  // Palette: amber / yellow / orange
  static const amber800 = Color(0xFF92400E);
  static const amber700 = Color(0xFFB45309);
  static const amber600 = Color(0xFFD97706);
  static const amber400 = Color(0xFFFBBF24);
  static const amber300 = Color(0xFFFCD34D);
  static const amber200 = Color(0xFFFDE68A);
  static const yellow700 = Color(0xFFA16207);
  static const yellow600 = Color(0xFFCA8A04);
  static const yellow500 = Color(0xFFEAB308);
  static const orange700 = Color(0xFFC2410C);
  static const orange600 = Color(0xFFEA580C);
  static const orange500 = Color(0xFFF97316);
  static const orange400 = Color(0xFFFB923C);
  static const orange300 = Color(0xFFFDBA74);
  static const deepOrange = Color(0xFFFF5722);

  // Palette: red / rose / pink
  static const red800 = Color(0xFF991B1B);
  static const red600 = Color(0xFFDC2626);
  static const red300 = Color(0xFFFCA5A5);
  static const rose700 = Color(0xFFBE123C);
  static const rose600 = Color(0xFFE11D48);
  static const rose500 = Color(0xFFF43F5E);
  static const rose400 = Color(0xFFFB7185);
  static const rose300 = Color(0xFFFDA4AF);
  static const pink800 = Color(0xFF9D174D);
  static const pink700 = Color(0xFFBE185D);
  static const pink600 = Color(0xFFDB2777);
  static const pink500 = Color(0xFFEC4899);
  static const pink400 = Color(0xFFF472B6);
  static const pink200 = Color(0xFFFBCFE8);
  static const pink100 = Color(0xFFFCE7F3);

  // Violet thương hiệu (tím đậm dùng cho chữ/nút/viền focus)
  static const violetInk = Color(0xFF5826A8);
  static const violet = Color(0xFF6233C4);
  static const violetBright = Color(0xFF8257E0);
  static const violetFocus = Color(0xFF7B5EA7);
  static const violetDusk = Color(0xFF3B1F73);
  static const violetLabel = Color(0xFF6B4FB0);
  static const violetIcon = Color(0xFF7C5CC4);

  // Logo
  static const logoTop = Color(0xFFA957D7);
  static const logoBottom = Color(0xFFABC1FD);
  static const logoGradientStart = Color(0xFF8E3FD0);
  static const logoGradientMid = Color(0xFF6C5CE7);
  static const logoGradientEnd = Color(0xFF6F8BF2);

  // Thương hiệu đối tác thanh toán
  static const brandVnpay = Color(0xFF005BAA);
  static const brandMomo = Color(0xFFA50064);

  // Plum: chữ tím than và xám lavender
  static const plumInk = Color(0xFF2B2440);
  static const plumBody = Color(0xFF3F3A52);
  static const plumText = Color(0xFF4B4560);
  static const plumTextSoft = Color(0xFF57506A);
  static const plumMuted = Color(0xFF6B6480);
  static const noteLabel = Color(0xFF7C6F99);
  static const reviewHint = Color(0xFF8A839A);
  static const lavenderMuted = Color(0xFF8B7FA8);
  static const coachHint = Color(0xFF8B83A0);
  static const lockedText = Color(0xFF8B8697);
  static const coachCaption = Color(0xFF8B8F99);
  static const lavenderHint = Color(0xFF9A93AB);
  static const disabledInk = Color(0xFF9C93AE);
  static const coachArrow = Color(0xFFA79FBA);
  static const lavenderFaint = Color(0xFFA9A3B8);
  static const weekChevron = Color(0xFFB8A3DB);
  static const lavenderIcon = Color(0xFFB8B0C8);

  // Lavender: viền, đường kẻ, track
  static const radioOff = Color(0xFFCFC7DD);
  static const navShadowDark = Color(0xFFCFCAD9);
  static const reviewAvatar = Color(0xFFC9BCE3);
  static const starOff = Color(0xFFD6D0E2);
  static const sheetGrabber = Color(0xFFD9D3E6);
  static const lockedBorder = Color(0xFFD9D5E3);
  static const sheetBorder = Color(0xFFDDD6EA);
  static const summaryDivider = Color(0xFFE2D9F0);
  static const stepperOff = Color(0xFFE2DCEB);
  static const stepTrack = Color(0xFFE4DDF0);
  static const proBorder = Color(0xFFE4D6FA);
  static const quickAddBorder = Color(0xFFE5E1EE);
  static const scoreTrack = Color(0xFFE5E1F0);
  static const optionBorder = Color(0xFFE6E0EF);
  static const lavenderLine = Color(0xFFE6E0F0);
  static const sandBorder = Color(0xFFE7DCC8);
  static const timelineDivider = Color(0xFFE7E2F0);
  static const noteBorder = Color(0xFFE9E1F7);
  static const softDivider = Color(0xFFE9E4F2);
  static const skeleton = Color(0xFFEAE6F2);
  static const analysisBorder = Color(0xFFECE5F7);
  static const lockedFill = Color(0xFFECEAF1);
  static const proDivider = Color(0xFFEDE8F4);
  static const coachBubbleBorder = Color(0xFFEDE8F5);
  static const cameraPlaceholder = Color(0xFFEDEDF0);
  static const trackLavender = Color(0xFFEEEAF5);
  static const sheetDivider = Color(0xFFEFEAF6);

  // Lavender: nền/surface
  static const neuAuthBase = Color(0xFFEEE6F6);
  static const neuBase = Color(0xFFF4F2F8);
  static const neuCtaBase = Color(0xFFD3C0EC);
  static const neuSecondaryBase = Color(0xFFE3DDEE);
  static const neuLavenderCard = Color(0xFFF1ECF8);
  static const neuVioletBase = Color(0xFFC9B3E6);
  static const neuMauveBase = Color(0xFFEDE7F4);
  static const neuPrimaryBase = Color(0xFFD0CDF4);
  static const neuPrimarySoftBase = Color(0xFFE7E5FA);
  static const neuErrorBase = Color(0xFFEDBBBB);
  static const neuErrorSoftBase = Color(0xFFF8E4E4);
  static const neuSuccessBase = Color(0xFFBFE3D2);
  static const neuWarningBase = Color(0xFFEEDDB2);
  static const neuWarningSoftBase = Color(0xFFF7EFDD);
  static const neuDisabledBase = Color(0xFFEDEAF2);
  static const lavenderFill = Color(0xFFEDE7F6);
  static const bankQrTint = Color(0xFFEDE7FB);
  static const coachChipBg = Color(0xFFF0EAFB);
  static const tipVioletBg = Color(0xFFF1EAFE);
  static const proTintViolet = Color(0xFFF3ECFF);
  static const sheetSurface = Color(0xFFF4F1F8);
  static const sheetTint = Color(0xFFF5F0FD);
  static const proSoftBg = Color(0xFFF6F0FF);
  static const resultGradientTop = Color(0xFFF6F1FD);
  static const suggestionsGradientTop = Color(0xFFF7F3FD);
  static const coachBackground = Color(0xFFF7F5FB);
  static const cameraBackground = Color(0xFFF7F7F8);
  static const reviewCardBg = Color(0xFFFAF8FD);
  static const cardBgSoft = Color(0xFFFBFAFD);

  // Nền/viền trạng thái (xanh, vàng, đỏ, hồng nhạt)
  static const mintBg = Color(0xFFDCF0E7);
  static const tipGreenBg = Color(0xFFE8F8EE);
  static const tipOrangeBg = Color(0xFFFEF3E2);
  static const tipYellowBg = Color(0xFFFEF9DC);
  static const coachWarningBg = Color(0xFFFBF2DC);
  static const coachErrorBg = Color(0xFFFDECEC);
  static const coachErrorBorder = Color(0xFFF5B5B5);
  static const paymentErrorBg = Color(0xFFFFE9E9);
  static const paymentWarningBg = Color(0xFFFFF6E5);
  static const reviewGradientTop = Color(0xFFFFF8EC);
  static const proTintAmber = Color(0xFFFFF4E6);
  static const proPinkBorder = Color(0xFFF5C2DD);
  static const fieldErrorFillBottom = Color(0xFFFFE8EF);
  static const fieldErrorFillTop = Color(0xFFFFF4F7);
  static const fieldErrorBadgeStart = Color(0xFFFF6B8B);
  static const fieldErrorText = Color(0xFFB4235A);
  static const paymentErrorBorder = Color(0xFFE5484D);
  static const paymentErrorText = Color(0xFF9B1C1F);
  static const paymentSuccessText = Color(0xFF0A6B4B);

  // Nút clay (top/bottom/ledge)
  static const clayVioletLedge = Color(0xFF44198A);
  static const clayDangerTop = Color(0xFFEC5B5B);
  static const clayDangerBottom = Color(0xFFD32F2F);
  static const clayDangerLedge = Color(0xFF9E1C1C);
  static const claySuccessTop = Color(0xFF1DB27E);
  static const claySuccessLedge = Color(0xFF056344);
  static const clayDisabledTop = Color(0xFFEFECF4);
  static const clayDisabledBottom = Color(0xFFE6E2EE);
  static const clayDisabledLedge = Color(0xFFD3CDDD);
  static const clayDisabledBorder = Color(0xFFDCD6E6);

  // Onboarding accent
  static const onboardingBlue = Color(0xFFCEE5FA);
  static const onboardingMint = Color(0xFFD4F4E6);
  static const onboardingLilac = Color(0xFFE6D3F4);

  // Trong suốt: đen/trắng
  static const blackA12 = Color(0x1F000000);
  static const blackA20 = Color(0x33000000);
  static const whiteA0 = Color(0x00FFFFFF);
  static const whiteA90 = Color(0xE6FFFFFF);
  static const whiteA92 = Color(0xEBFFFFFF);
  static const whiteA94 = Color(0xF0FFFFFF);
  static const whiteA95 = Color(0xF2FFFFFF);
  static const whiteA97 = Color(0xF7FFFFFF);

  // Trong suốt: bóng và glow màu (tên = màu gốc + alpha %)
  static const violetA05 = Color(0x0D6233C4);
  static const violetA10 = Color(0x1A6233C4);
  static const violetA20 = Color(0x336233C4);
  static const shadowPlumA06 = Color(0x0F2A1B4D);
  static const inkA08 = Color(0x141F2937);
  static const inkA18 = Color(0x2E1F2937);
  static const violet900A08 = Color(0x144C1D95);
  static const violet900A18 = Color(0x2E4C1D95);
  static const violet900A22 = Color(0x384C1D95);
  static const lavenderShadowA08 = Color(0x146B5A8E);
  static const lavenderShadowA12 = Color(0x1F6B5A8E);
  static const lavenderShadowA18 = Color(0x2E6B5A8E);
  static const secondaryA08 = Color(0x147C3AED);
  static const secondaryA12 = Color(0x1F7C3AED);
  static const secondaryA14 = Color(0x247C3AED);
  static const secondaryA15 = Color(0x267C3AED);
  static const secondaryA18 = Color(0x2E7C3AED);
  static const authSheetShadow = Color(0x2AC9BEDD);
  static const plumInkA20 = Color(0x332B2440);
  static const plumInkA28 = Color(0x472B2440);
  static const plumInkA45 = Color(0x732B2440);
  static const purple500A20 = Color(0x33A855F7);
  static const purple500A25 = Color(0x40A855F7);
  static const rose600A20 = Color(0x33E11D48);
  static const rose600A25 = Color(0x40E11D48);
  static const violetNightA25 = Color(0x40310A65);
  static const violet700A35 = Color(0x596D28D9);
  static const nightPlumA45 = Color(0x731F1633);
  static const errorInkA50 = Color(0x80B91C1C);
  static const errorInkA72 = Color(0xB8B91C1C);
  static const green600A55 = Color(0x8C16A34A);
  static const violet400A00 = Color(0x00A78BFA);
  static const violet300A50 = Color(0x80C4B5FD);
  static const violet300A90 = Color(0xE6C4B5FD);
}
