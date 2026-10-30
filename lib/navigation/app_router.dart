import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/app_status_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/onboarding_provider.dart';
import '../providers/profile_provider.dart';
import '../screens/app_status/maintenance_screen.dart';
import 'auth_flow.dart';
import 'main_shell.dart';
import 'navigation_types.dart';
import 'onboarding_flow.dart';
import 'page_transitions.dart';
import 'pro_flow.dart';
import 'profile_flow.dart';

// ── Root navigator key ─────────────────────────────────────────────────────────
// A single GlobalKey shared between GoRouter and the app-status dialog logic in
// main.dart.  Using an explicit key (rather than routerDelegate internals) is
// the stable, public-API way to get a BuildContext for showDialog calls from
// outside the widget tree.

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

// ── Router notifier ───────────────────────────────────────────────────────────

class _RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  _RouterNotifier(this._ref) {
    // Re-evaluate redirect whenever any of these providers change.
    _ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    _ref.listen(onboardingNotifierProvider, (_, __) => notifyListeners());
    // Listening to appStatusNotifierProvider keeps it alive for the lifetime
    // of the router and triggers re-evaluation on maintenance state changes.
    _ref.listen(appStatusNotifierProvider, (_, __) => notifyListeners());
    // Profile completion gate (B1) — re-evaluate when GET /profile
    // resolves/refreshes (incl. after login-as-another-account refetch).
    _ref.listen(profileNotifierProvider, (_, __) => notifyListeners());
  }

  String? redirect(_, GoRouterState state) {
    final authState = _ref.read(authNotifierProvider);
    final onboardingState = _ref.read(onboardingNotifierProvider);
    final appStatusState = _ref.read(appStatusNotifierProvider);

    // Wait for auth and onboarding to resolve before redirecting.
    if (authState.isLoading || onboardingState.isLoading) return null;

    final path = state.uri.path;

    // ── Maintenance (highest priority) ──────────────────────────────────────────
    //
    // Only act when we have confirmed status data.  While appStatus is loading
    // (or errored → valueOrNull == null), we skip the maintenance check so a
    // slow network never blocks the app on first launch.
    final appStatus = appStatusState.valueOrNull;
    if (appStatus != null && appStatus.maintenance.active) {
      if (!appStatus.maintenance.allowLogin) {
        // Block every route — redirect anything that isn't already /maintenance.
        return path == AppRoutes.maintenance ? null : AppRoutes.maintenance;
      } else {
        // allowLogin=true — /auth/* routes remain reachable; everything else
        // (including main app routes) redirects to the maintenance screen.
        if (path.startsWith('/auth') || path == AppRoutes.maintenance) {
          return null;
        }
        return AppRoutes.maintenance;
      }
    }

    // If the user is sitting on /maintenance but maintenance is now off (admin
    // disabled it and app resumed), redirect them to the correct landing page.
    // Guard: only redirect away when we actually have status data confirming
    // maintenance is inactive (appStatus != null but .active == false).
    if (path == AppRoutes.maintenance) {
      if (appStatus == null) return null; // still loading; keep them waiting
      // Status loaded and maintenance.active == false (handled above), so
      // redirect to the appropriate screen.
      final isAuth = authState.valueOrNull ?? false;
      final hasOnboarded = onboardingState.valueOrNull ?? false;
      if (!isAuth) return AppRoutes.authWelcome;
      if (!hasOnboarded) return AppRoutes.onboarding;
      return AppRoutes.mainHome;
    }

    // ── Normal auth / onboarding flow (unchanged from original) ─────────────────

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

    // ── Profile completion gate (B1) ────────────────────────────────────────
    // Sau login + onboarding, GET /profile phải hoàn tất trước khi vào main.
    // - Đang tải (chưa có value) → đứng yên ở route hiện tại; router tự chạy
    //   lại redirect khi profile resolve. (Không đẩy về /onboarding — sẽ làm
    //   flash màn onboarding mỗi lần mở app / login / refetch.)
    // - Lỗi mạng (AsyncError, không có value) → KHÔNG khoá user, cho vào main.
    // - completed == false → bắt buộc màn Hoàn thiện hồ sơ.
    // - Đã completed mà đang ở màn setup → để màn setup tự điều hướng sau khi
    //   hiển thị mục tiêu kcal (không redirect ở đây).
    final profileAsync = _ref.read(profileNotifierProvider);
    if (profileAsync.isLoading && !profileAsync.hasValue) {
      return null;
    }
    final profile = profileAsync.valueOrNull;
    if (profile != null && !profile.completed) {
      return path == AppRoutes.profileSetup ? null : AppRoutes.profileSetup;
    }
    if (path == AppRoutes.profileSetup) return null;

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
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.authWelcome,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      // Maintenance blocker — accessible without authentication.
      GoRoute(
        path: AppRoutes.maintenance,
        pageBuilder: (_, state) =>
            fadeThroughPage(state: state, child: const MaintenanceScreen()),
      ),
      ...authRoutes,
      ...onboardingRoutes,
      ...profileRoutes,
      ...proRoutes,
      // StatefulShellRoute for the 4 persistent tabs (home/stats/messages/profile).
      mainShellRoute,
      // Camera là route toàn màn hình ngoài shell — CameraController không
      // bị giữ sống khi đang ở các tab khác.
      cameraRoute,
      // Màn kết quả phân tích dinh dưỡng — navigate từ camera sau khi xác nhận ảnh.
      nutritionRoute,
    ],
  );
  ref.onDispose(() {
    router.dispose();
    notifier.dispose();
  });
  return router;
});
