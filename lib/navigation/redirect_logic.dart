import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/app_status.dart';
import '../data/models/health_profile.dart';
import 'navigation_types.dart';

/// Logic redirect của router, tách thành hàm thuần để test được.
/// Trả về route cần chuyển tới, hoặc null nếu giữ nguyên [path].
String? resolveRedirect({
  required AsyncValue<bool> authState,
  required AsyncValue<bool> onboardingState,
  required AsyncValue<AppStatus> appStatusState,
  required AsyncValue<HealthProfile?> profileAsync,
  required String path,
}) {
  // Wait for auth and onboarding to resolve before redirecting.
  if (authState.isLoading || onboardingState.isLoading) return null;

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
