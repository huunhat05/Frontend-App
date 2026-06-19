import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import 'auth_flow.dart';
import 'main_shell.dart';
import 'navigation_types.dart';
import 'onboarding_flow.dart';

class _RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  _RouterNotifier(this._ref) {
    _ref.listen<AuthNotifier>(authProvider, (_, __) => notifyListeners());
  }

  String? redirect(_, GoRouterState state) {
    final auth = _ref.read(authProvider);

    if (auth.isLoading) return null;

    final path = state.uri.path;
    final isAuth = auth.isAuthenticated;

    if (!isAuth) {
      return path.startsWith('/auth') ? null : AppRoutes.authWelcome;
    }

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
      mainShellRoute,
    ],
  );
});
