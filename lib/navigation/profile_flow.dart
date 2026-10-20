import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import 'page_transitions.dart';
import '../screens/profile/profile_form_screen.dart';
import '../screens/profile/change_password_screen.dart';

/// Routes ngoài shell (không có bottom nav) cho form hồ sơ sức khỏe —
/// dùng chung [ProfileFormScreen] cho cả 2 chế độ (setup bắt buộc / edit).
final profileRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.profileSetup,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const ProfileFormScreen(mode: ProfileFormMode.setup)),
  ),
  GoRoute(
    path: AppRoutes.profileEdit,
    pageBuilder: (_, state) => framedPage(state: state, navIndex: 4, child: const ProfileFormScreen(mode: ProfileFormMode.edit)),
  ),
  GoRoute(
    path: AppRoutes.profileChangePassword,
    pageBuilder: (_, state) => framedPage(state: state, navIndex: 4, child: const ChangePasswordScreen()),
  ),
];
