import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import '../screens/onboarding/onboarding_screen.dart';

final onboardingRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.onboarding,
    builder: (_, __) => const OnboardingScreen(),
  ),
];
