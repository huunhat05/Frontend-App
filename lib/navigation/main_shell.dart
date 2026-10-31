import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import 'page_transitions.dart';
import '../screens/main/ai_coach_screen.dart';
import '../screens/main/camera_screen.dart';
import '../screens/main/home_screen.dart';
import '../screens/main/nutrition_result_screen.dart';
import '../screens/main/profile_screen.dart';
import '../screens/main/stats_screen.dart';
import '../widgets/nav_bar/curved_nav_bar.dart';
import '../widgets/review/review_prompt_host.dart';
import '../widgets/nutrition/analysis_indicator.dart';

// Tab giữ NoTransitionPage có chủ đích: StatefulShellRoute.indexedStack chỉ đổi
// visibility giữa các branch (không push/pop page) nên transition của page
// không chạy khi đổi tab; muốn crossfade phải bọc AnimatedSwitcher/Opacity quanh
// IndexedStack → rebuild/repaint các màn nặng. Giữ chuyển tab tức thì.

// StatefulShellRoute.indexedStack giữ sống mọi branch navigator trong IndexedStack nên đổi tab chỉ là bật/tắt visibility,
// không dựng lại widget, không mất state/AnimationController (ShellRoute cũ mount lại màn mỗi lần go(tab) gây lag).
// Camera (slot 2) cố ý KHÔNG là branch: giữ CameraController sống khi ở tab khác tốn pin và giữ tài nguyên phần cứng.
// Thứ tự branch: 0=home 1=stats 2=messages 3=profile.
// Index hiển thị trên CurvedNavBar: 0=home 1=stats [2=camera FAB, route riêng] 3=messages 4=profile.

final mainShellRoute = StatefulShellRoute.indexedStack(
  builder: (_, __, navigationShell) => MainShell(navigationShell: navigationShell),
  branches: [
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: AppRoutes.mainHome,
          pageBuilder: (_, __) => const NoTransitionPage(child: HomeScreen()),
        ),
      ],
    ),
    StatefulShellBranch(
      // Dựng sẵn khi vào shell → lần đầu bấm tab không bị khựng (build +
      // layout lần đầu ~150ms trên máy yếu) và dữ liệu có sẵn.
      preload: true,
      routes: [
        GoRoute(
          path: AppRoutes.mainStats,
          pageBuilder: (_, __) => const NoTransitionPage(child: StatsScreen()),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: AppRoutes.mainMessages,
          pageBuilder: (_, __) => const NoTransitionPage(child: AiCoachScreen()),
        ),
      ],
    ),
    StatefulShellBranch(
      // Dựng sẵn khi vào shell → lần đầu bấm tab không bị khựng (build +
      // layout lần đầu ~150ms trên máy yếu) và dữ liệu có sẵn.
      preload: true,
      routes: [
        GoRoute(
          path: AppRoutes.mainProfile,
          pageBuilder: (_, __) => const NoTransitionPage(child: ProfileScreen()),
        ),
      ],
    ),
  ],
);

// Camera là route toàn màn hình độc lập — không có bottom nav, không cần
// giữ state.  Query param `?from=` giúp nút đóng trở về tab đã mở camera.
final cameraRoute = GoRoute(
  path: AppRoutes.mainCamera,
  pageBuilder: (_, state) => fadePage(
    state: state,
    child: const CameraScreen(),
  ),
);

// Route màn kết quả dinh dưỡng — nhận imagePath qua extra.
final nutritionRoute = GoRoute(
  path: AppRoutes.mainNutrition,
  pageBuilder: (context, state) => fadeThroughPage(
    state: state,
    // extra null = mở lại từ pill nổi → màn lấy ảnh/kết quả từ job nền.
    child: NutritionResultScreen(imagePath: state.extra as String?),
  ),
);


class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  const MainShell({super.key, required this.navigationShell});

  // Đổi index nav-bar hiển thị (0..4) sang index branch (0..3). Index 2 là camera FAB, không có branch.
  static const _navToBranch = <int>[0, 1, -1, 2, 3];

  // Đổi index branch (0..3) sang index nav-bar hiển thị (0..4).
  static const _branchToNav = <int>[0, 1, 3, 4];

  void _onNavTap(BuildContext context, int navIndex, String path) {
    if (navIndex == 2) {
      // Camera FAB: push (không phải go) → shell + các tab vẫn sống bên dưới,
      // đóng camera chỉ cần pop. go() thay cả stack nên mỗi lần đóng camera
      // phải dựng lại toàn bộ shell (~200ms khựng).
      // `from` vẫn giữ cho trường hợp vào thẳng /main/camera (không có gì để pop).
      context.push('${AppRoutes.mainCamera}?from=$path');
    } else {
      final branchIndex = _navToBranch[navIndex];
      // goBranch giữ nguyên stack điều hướng và vị trí scroll của từng branch, và mở location ban đầu nếu branch chưa từng được mở.
      navigationShell.goBranch(
        branchIndex,
        initialLocation: branchIndex == navigationShell.currentIndex,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentNavIndex = _branchToNav[navigationShell.currentIndex];
    final path = GoRouterState.of(context).uri.path;

    // Stack bọc ngoài Scaffold: pill nổi báo phân tích ảnh chạy nền nằm trên
    // các tab (và tự bị che khi camera/màn kết quả đẩy lên trên shell).
    return Stack(
      children: [
        Scaffold(
          body: navigationShell,
          extendBody: true,
          bottomNavigationBar: CurvedNavBar(
            currentIndex: currentNavIndex,
            onTap: (navIndex) => _onNavTap(context, navIndex, path),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AnalysisIndicator(showPill: navigationShell.currentIndex != 2),
        ),
        // Mời đánh giá chỉ khi ở tab Trang chủ và shell là route trên cùng
        // (không có camera/màn kết quả/sheet root phủ lên).
        ReviewPromptHost(
          active: navigationShell.currentIndex == 0 &&
              (ModalRoute.of(context)?.isCurrent ?? true),
        ),
      ],
    );
  }
}
