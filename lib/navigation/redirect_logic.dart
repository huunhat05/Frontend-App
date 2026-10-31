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
  // Chờ auth và onboarding resolve xong rồi mới redirect.
  if (authState.isLoading || onboardingState.isLoading) return null;

  // Bảo trì (ưu tiên cao nhất). Chỉ xử lý khi đã có status xác nhận; lúc đang tải hoặc lỗi
  // (valueOrNull == null) thì bỏ qua để mạng chậm không chặn app ở lần mở đầu.
  final appStatus = appStatusState.valueOrNull;
  if (appStatus != null && appStatus.maintenance.active) {
    if (!appStatus.maintenance.allowLogin) {
      // Chặn mọi route, trừ /maintenance.
      return path == AppRoutes.maintenance ? null : AppRoutes.maintenance;
    } else {
      // allowLogin=true: vẫn cho vào /auth/*, còn lại (kể cả route chính) redirect sang màn bảo trì.
      if (path.startsWith('/auth') || path == AppRoutes.maintenance) {
        return null;
      }
      return AppRoutes.maintenance;
    }
  }

  // Đang ở /maintenance nhưng bảo trì đã tắt (admin tắt, app resume) thì đưa về màn phù hợp.
  // Chỉ redirect khi có status xác nhận bảo trì không còn active.
  if (path == AppRoutes.maintenance) {
    if (appStatus == null) return null;  // đang tải, giữ nguyên để chờ
    // Status đã tải và maintenance.active == false (xử lý ở trên).
    final isAuth = authState.valueOrNull ?? false;
    final hasOnboarded = onboardingState.valueOrNull ?? false;
    if (!isAuth) return AppRoutes.authWelcome;
    if (!hasOnboarded) return AppRoutes.onboarding;
    return AppRoutes.mainHome;
  }


  final isAuth = authState.valueOrNull ?? false;
  final hasCompletedOnboarding = onboardingState.valueOrNull ?? false;

  // Chưa đăng nhập: luôn vào luồng auth.
  if (!isAuth) {
    return path.startsWith('/auth') ? null : AppRoutes.authWelcome;
  }

  // Đã đăng nhập nhưng chưa onboarding: chuyển sang onboarding.
  if (!hasCompletedOnboarding) {
    return path.startsWith('/onboarding') ? null : AppRoutes.onboarding;
  }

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

  // Đã đăng nhập và onboarding xong: đẩy các trang auth/onboarding về home.
  if (path.startsWith('/auth') || path.startsWith('/onboarding')) {
    return AppRoutes.mainHome;
  }

  if (path == '/' || path == '/main') return AppRoutes.mainHome;

  return null;
}
