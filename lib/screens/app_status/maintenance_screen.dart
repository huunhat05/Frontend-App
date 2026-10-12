import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/app_status_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';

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
        // Màn rộng: giới hạn 520px cho card (mobile không đổi).
        child: MaxWidthBox(
          maxWidth: 520,
          alignment: Alignment.center,
          child: Center(
          // Cuộn khi message từ backend dài / màn nhỏ — tránh overflow.
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            // Shell neu card trắng r28.
            child: NeuCard(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Icon — khối neu vàng nhạt.
                  Padding(
                    padding: const EdgeInsets.only(bottom: NeuDepth.l),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: neuDeco(
                        NeuTones.warningSoft,
                        r: 28,
                        d: NeuDepth.l,
                      ),
                      child: Stack(
                        children: [
                          const Center(
                            child: Icon(
                              Icons.construction_rounded,
                              size: 48,
                              color: AppColors.warning,
                            ),
                          ),
                          neuGloss(w: 30, h: 7),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Heading
                  Text(
                    'Đang bảo trì',
                    style: NeuText.heading26,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),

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

                  // When allowLogin=true the admin wants users to still be
                  // able to log in (e.g. for emergency access).
                  if (allowLogin) ...[
                    const SizedBox(height: 28),
                    NeuButton(
                      onPressed: () => context.go(AppRoutes.authLogin),
                      tone: NeuTones.primary,
                      height: 50,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.login_rounded,
                            size: 18,
                            color: NeuTones.primary.onColor,
                          ),
                          const SizedBox(width: 8),
                          Text('Đăng nhập', style: NeuText.button16Ink),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}
