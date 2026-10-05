import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import 'page_transitions.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/verify_otp_screen.dart';
import '../screens/auth/welcome_screen.dart';

final authRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.authWelcome,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const WelcomeScreen()),
  ),
  GoRoute(
    path: AppRoutes.authLogin,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const LoginScreen()),
  ),
  GoRoute(
    path: AppRoutes.authSignup,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const SignupScreen()),
  ),
  GoRoute(
    path: AppRoutes.authForgotPassword,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const ForgotPasswordScreen()),
  ),
  GoRoute(
    // /auth/verify-otp?email=user@example.com
    path: AppRoutes.authVerifyOtp,
    pageBuilder: (_, state) {
      final email = state.uri.queryParameters['email'] ?? '';
      return fadeThroughPage(state: state, child: VerifyOtpScreen(email: email));
    },
  ),
  GoRoute(
    // /auth/reset-password?email=user@example.com
    path: AppRoutes.authResetPassword,
    pageBuilder: (_, state) {
      final email = state.uri.queryParameters['email'] ?? '';
      return fadeThroughPage(state: state, child: ResetPasswordScreen(email: email));
    },
  ),
];
