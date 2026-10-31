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
import 'redirect_logic.dart';

// GlobalKey dùng chung giữa GoRouter và logic dialog app-status trong main.dart; là cách public API ổn định để có BuildContext cho showDialog từ ngoài widget tree.

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');


class _RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  _RouterNotifier(this._ref) {
    // Đánh giá lại redirect khi bất kỳ provider nào dưới đây đổi.
    _ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    _ref.listen(onboardingNotifierProvider, (_, __) => notifyListeners());
    // Listen appStatusNotifierProvider để giữ nó sống cùng router và đánh giá lại khi trạng thái bảo trì đổi.
    _ref.listen(appStatusNotifierProvider, (_, __) => notifyListeners());
    // Profile completion gate (B1): đánh giá lại khi GET /profile resolve/refresh (kể cả refetch sau khi đăng nhập tài khoản khác).
    _ref.listen(profileNotifierProvider, (_, __) => notifyListeners());
  }

  String? redirect(_, GoRouterState state) {
    // Đọc state từ providers rồi giao cho hàm thuần resolveRedirect.
    return resolveRedirect(
      authState: _ref.read(authNotifierProvider),
      onboardingState: _ref.read(onboardingNotifierProvider),
      appStatusState: _ref.read(appStatusNotifierProvider),
      profileAsync: _ref.read(profileNotifierProvider),
      path: state.uri.path,
    );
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
      // Màn bảo trì, truy cập được khi chưa đăng nhập.
      GoRoute(
        path: AppRoutes.maintenance,
        pageBuilder: (_, state) =>
            fadeThroughPage(state: state, child: const MaintenanceScreen()),
      ),
      ...authRoutes,
      ...onboardingRoutes,
      ...profileRoutes,
      ...proRoutes,
      // StatefulShellRoute cho 4 tab giữ trạng thái (home/stats/messages/profile).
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
