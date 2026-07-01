import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/verify_otp_screen.dart';
import '../screens/auth/welcome_screen.dart';

final authRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.authWelcome,
    builder: (_, __) => const WelcomeScreen(),
  ),
  GoRoute(
    path: AppRoutes.authLogin,
    builder: (_, __) => const LoginScreen(),
  ),
  GoRoute(
    path: AppRoutes.authSignup,
    builder: (_, __) => const SignupScreen(),
  ),
  GoRoute(
    path: AppRoutes.authForgotPassword,
    builder: (_, __) => const ForgotPasswordScreen(),
  ),
  GoRoute(
    // /auth/verify-otp?email=user@example.com
    path: AppRoutes.authVerifyOtp,
    builder: (_, state) {
      final email = state.uri.queryParameters['email'] ?? '';
      return VerifyOtpScreen(email: email);
    },
  ),
  GoRoute(
    // /auth/reset-password?email=user@example.com
    path: AppRoutes.authResetPassword,
    builder: (_, state) {
      final email = state.uri.queryParameters['email'] ?? '';
      return ResetPasswordScreen(email: email);
    },
  ),
];
