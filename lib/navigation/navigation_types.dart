abstract final class AppRoutes {
  static const authWelcome = '/auth/welcome';
  static const authLogin = '/auth/login';
  static const authSignup = '/auth/signup';
  static const authForgotPassword = '/auth/forgot-password';

  /// OTP verification screen.
  /// Pass the email as a query parameter: /auth/verify-otp?email=...
  static const authVerifyOtp = '/auth/verify-otp';

  /// Reset password screen (bước 2 của luồng quên mật khẩu).
  /// Truyền email qua query parameter: /auth/reset-password?email=...
  static const authResetPassword = '/auth/reset-password';

  /// Full-screen maintenance blocker shown when the backend signals downtime.
  static const maintenance = '/maintenance';

  static const onboarding = '/onboarding';

  /// Màn "Hoàn thiện hồ sơ" bắt buộc sau login+onboarding khi
  /// `GET /profile` trả `completed == false`. Ngoài shell (không có nav bar).
  static const profileSetup = '/profile/setup';

  /// Màn chỉnh sửa hồ sơ — mở từ tab Profile ("Chỉnh sửa hồ sơ"), điền sẵn.
  static const profileEdit = '/profile/edit';

  /// Màn đổi mật khẩu — mở từ tab Profile ("Đổi mật khẩu"), yêu cầu đăng nhập.
  static const profileChangePassword = '/profile/change-password';

  static const mainHome = '/main/home';
  static const mainStats = '/main/stats';
  static const mainCamera = '/main/camera';
  static const mainMessages = '/main/messages';
  static const mainProfile = '/main/profile';

  /// Màn kết quả phân tích dinh dưỡng — nhận imagePath qua GoRouterState.extra.
  static const mainNutrition = '/main/nutrition';

  /// Gói Pro: giới thiệu + chọn gói → thanh toán → chờ thanh toán → hoàn tất.
  /// Ngoài shell (toàn màn hình, không nav) để tập trung vào luồng mua.
  static const pro = '/pro';

  /// ?cycle=MONTHLY|YEARLY
  static const proCheckout = '/pro/checkout';

  /// extra: CheckoutSession
  static const proPayment = '/pro/payment';

  /// extra: BillingCycle?
  static const proSuccess = '/pro/success';
}
