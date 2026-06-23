import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../providers/onboarding_provider.dart';
import 'auth_flow.dart';
import 'main_shell.dart';
import 'navigation_types.dart';
import 'onboarding_flow.dart';

class _RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  _RouterNotifier(this._ref) {
    // Re-evaluate redirect whenever auth or onboarding state changes.
    _ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    _ref.listen(onboardingNotifierProvider, (_, __) => notifyListeners());
  }

  String? redirect(_, GoRouterState state) {
    final authState = _ref.read(authNotifierProvider);
    final onboardingState = _ref.read(onboardingNotifierProvider);

    // Wait for both async providers to resolve before redirecting.
    if (authState.isLoading || onboardingState.isLoading) return null;

    final path = state.uri.path;
    final isAuth = authState.valueOrNull ?? false;
    final hasCompletedOnboarding = onboardingState.valueOrNull ?? false;

    // Not authenticated → always land on auth flow.
    if (!isAuth) {
      return path.startsWith('/auth') ? null : AppRoutes.authWelcome;
    }

    // Authenticated but onboarding not done → send to onboarding.
    if (!hasCompletedOnboarding) {
      return path.startsWith('/onboarding') ? null : AppRoutes.onboarding;
    }

    // Authenticated and onboarded → kick off auth/onboarding pages to home.
    if (path.startsWith('/auth') || path.startsWith('/onboarding')) {
      return AppRoutes.mainHome;
    }

    if (path == '/' || path == '/main') return AppRoutes.mainHome;

    return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);
  return GoRouter(
    initialLocation: AppRoutes.authWelcome,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      ...authRoutes,
      ...onboardingRoutes,
      // StatefulShellRoute for the 4 persistent tabs (home/stats/messages/profile).
      mainShellRoute,
      // Camera là route toàn màn hình ngoài shell — CameraController không
      // bị giữ sống khi đang ở các tab khác.
      cameraRoute,
      // Màn kết quả phân tích dinh dưỡng — navigate từ camera sau khi xác nhận ảnh.
      nutritionRoute,
    ],
  );
});
