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

// ─── Shell route ──────────────────────────────────────────────────────────────
//
// Previously used ShellRoute with `body: child`.  Every context.go(tab) with
// that approach destroys the outgoing screen's element tree and mounts a brand
// new one for the incoming tab — including all AnimationControllers,
// ScrollControllers, and the full widget subtrees for the home feed (6 post
// cards each with RadialGradient/SweepGradient + one AnimationController).
// That cold-mount cost is the source of tab-switch lag.
//
// Fix: StatefulShellRoute.indexedStack keeps all branch navigators alive in
// an IndexedStack, so switching tabs is a visibility toggle at the render-object
// level — no widget inflation, no state loss, no AnimationController recreation.
//
// Camera (slot 2) is intentionally NOT a branch in this shell.  Keeping the
// CameraController alive while other tabs are visible would waste battery and
// hold a hardware resource in the background.  Camera is a separate full-screen
// GoRoute defined below.
//
// Branch order:  0=home  1=stats  2=messages  3=profile
// Displayed tab indices passed to CurvedNavBar:
//   0=home  1=stats  [2=camera FAB → separate route]  3=messages  4=profile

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

// ─── Shell scaffold ───────────────────────────────────────────────────────────
//
// Branch index → nav-bar display index mapping:
//   branch 0 (home)     → navIndex 0
//   branch 1 (stats)    → navIndex 1
//   camera FAB          → navIndex 2  (handled separately, routes to cameraRoute)
//   branch 2 (messages) → navIndex 3
//   branch 3 (profile)  → navIndex 4

class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  const MainShell({super.key, required this.navigationShell});

  // Map display nav-bar index (0..4) → branch index (0..3).
  // Index 2 is the camera FAB and has no branch; tapping it navigates away.
  static const _navToBranch = <int>[0, 1, -1, 2, 3];

  // Map branch index (0..3) → display nav-bar index (0..4).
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
      // goBranch keeps each branch's own navigation stack and scroll
      // position alive, while navigating to the branch's initial location
      // if the branch has never been visited yet.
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
