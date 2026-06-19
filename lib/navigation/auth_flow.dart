import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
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
];
