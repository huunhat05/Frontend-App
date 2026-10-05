import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import 'page_transitions.dart';
import '../screens/onboarding/onboarding_screen.dart';

final onboardingRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.onboarding,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const OnboardingScreen()),
  ),
];
