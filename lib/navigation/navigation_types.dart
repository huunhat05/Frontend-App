abstract final class AppRoutes {
  static const authWelcome = '/auth/welcome';
  static const authLogin = '/auth/login';
  static const authSignup = '/auth/signup';
  static const authForgotPassword = '/auth/forgot-password';

  /// OTP verification screen.
  /// Pass the email as a query parameter: /auth/verify-otp?email=...
  static const authVerifyOtp = '/auth/verify-otp';

  static const onboarding = '/onboarding';

  static const mainHome = '/main/home';
  static const mainStats = '/main/stats';
  static const mainCamera = '/main/camera';
  static const mainMessages = '/main/messages';
  static const mainProfile = '/main/profile';

  /// Màn kết quả phân tích dinh dưỡng — nhận imagePath qua GoRouterState.extra.
  static const mainNutrition = '/main/nutrition';
}
