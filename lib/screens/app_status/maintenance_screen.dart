import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/app_status_provider.dart';
import '../../theme/app_colors.dart';

/// Full-screen blocker shown while [MaintenanceStatus.active] is true.
///
/// The router redirect drives navigation to this screen; this widget only
/// renders the UI.  When [MaintenanceStatus.allowLogin] is true the router
/// still permits /auth/* routes, so the user can reach the login screen via
/// the link at the bottom of this screen.
class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appStatus = ref.watch(appStatusNotifierProvider).valueOrNull;
    final maintenance = appStatus?.maintenance;
    final message = maintenance?.message;
    final allowLogin = maintenance?.allowLogin ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.construction_rounded,
                  size: 48,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(height: 28),

              // Heading
              const Text(
                'Đang bảo trì',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Message from backend, or a sensible Vietnamese fallback.
              Text(
                message ??
                    'Hệ thống đang được nâng cấp để phục vụ bạn tốt hơn.\nVui lòng quay lại sau.',
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.6,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // When allowLogin=true the admin wants users to still be able to
              // log in (e.g. for emergency access).  Surface a subtle link to
              // the login screen.
              if (allowLogin)
                TextButton.icon(
                  onPressed: () => context.go(AppRoutes.authLogin),
                  icon: const Icon(
                    Icons.login_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  label: const Text(
                    'Đăng nhập',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
