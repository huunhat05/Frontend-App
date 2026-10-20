import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../utils/responsive.dart';
import '../widgets/layout/desktop_frame.dart';

// ─── Page transitions ─────────────────────────────────────────────────────────
//
// Chỉ dùng FadeTransition / SlideTransition / ScaleTransition (đều chạy trên
// compositor, không rebuild subtree, không saveLayer nặng, không BackdropFilter).
// Khi người dùng bật "giảm chuyển động" (MediaQuery.disableAnimations) →
// hiển thị trang ngay lập tức.

const Duration _kForward = Duration(milliseconds: 300);
const Duration _kReverse = Duration(milliseconds: 220);
const Duration _kFade = Duration(milliseconds: 200);

/// Fade + trượt nhẹ lên (~12px) + scale 0.98→1. Dùng cho auth, onboarding,
/// các màn chi tiết (Pro, checkout, payment, hồ sơ...).
CustomTransitionPage<T> fadeThroughPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{...state.pathParameters},
    restorationId: state.pageKey.value,
    child: child,
    transitionDuration: _kForward,
    reverseTransitionDuration: _kReverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          // 0.015 * ~800px ≈ 12px.
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Chỉ crossfade — dùng cho màn nặng (camera).
CustomTransitionPage<T> fadePage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{...state.pathParameters},
    restorationId: state.pageKey.value,
    child: child,
    transitionDuration: _kFade,
    reverseTransitionDuration: _kFade,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
        child: child,
      );
    },
  );
}

/// Trang con ngoài shell: mobile giữ hiệu ứng cũ ([heavy] → chỉ crossfade,
/// còn lại fade-through); màn rộng bọc thêm [DesktopFrame] và CHỈ crossfade —
/// thanh bên của trang mới đè đúng lên thanh bên cũ nên trông như đứng yên
/// (trượt / scale sẽ làm nó giật).
CustomTransitionPage<T> framedPage<T>({
  required GoRouterState state,
  required Widget child,
  int navIndex = -1,
  bool heavy = false,
}) {
  final mobile = heavy
      ? fadePage<T>(state: state, child: child)
      : fadeThroughPage<T>(state: state, child: child);
  return CustomTransitionPage<T>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{...state.pathParameters},
    restorationId: state.pageKey.value,
    child: DesktopFrame(navIndex: navIndex, child: child),
    transitionDuration: mobile.transitionDuration,
    reverseTransitionDuration: mobile.reverseTransitionDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (!context.isWide) {
        return mobile.transitionsBuilder(
            context, animation, secondaryAnimation, child);
      }
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: child,
      );
    },
  );
}
