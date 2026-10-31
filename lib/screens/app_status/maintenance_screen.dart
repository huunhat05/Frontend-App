import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../constants/app_messages.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/app_status_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/maintenance_helpers.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/neu/neu.dart';

/// Full-screen blocker shown while [MaintenanceStatus.active] is true.
///
/// The router redirect drives navigation to this screen; this widget only
/// renders the UI.  When [MaintenanceStatus.allowLogin] is true the router
/// still permits /auth/* routes, so the user can reach the login screen via
/// the link at the bottom of this screen.
///
/// Màn hình tự kiểm tra lại trạng thái ~30 s ± 5 s một lần khi app ở
/// foreground, và có nút "Thử lại" thủ công. Khi hết bảo trì,
/// [AppStatusNotifier] đổi state → router (refreshListenable) tự chuyển user
/// về đúng màn hình; widget này không tự điều hướng.
class MaintenanceScreen extends ConsumerStatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  ConsumerState<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends ConsumerState<MaintenanceScreen>
    with WidgetsBindingObserver {
  final Random _random = Random();
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // lifecycleState null (chưa có / môi trường test) → coi như foreground.
    final life = WidgetsBinding.instance.lifecycleState;
    if (life == null || life == AppLifecycleState.resumed) _scheduleNext();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // Chỉ kiểm tra định kỳ khi foreground: background → dừng timer; resume →
  // chạy lại (main.dart đã refetch status ngay lúc resume).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleNext();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _scheduleNext() {
    _timer?.cancel();
    _timer = Timer(maintenanceRecheckDelay(_random), () async {
      await _check(manual: false);
      if (mounted && _timer != null) _scheduleNext();
    });
  }

  Future<void> _check({required bool manual}) async {
    if (_checking || !mounted) return;
    setState(() => _checking = true);
    try {
      final status = await ref.refresh(appStatusNotifierProvider.future);
      if (manual && mounted && status.maintenance.active) {
        AppToast.info(
          context,
          AppMessages.stillInMaintenance,
        );
      }
    } catch (_) {
      // Notifier đã nuốt lỗi mạng; không còn gì để xử lý.
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appStatus = ref.watch(appStatusNotifierProvider).valueOrNull;
    final maintenance = appStatus?.maintenance;
    final message = maintenance?.message;
    final allowLogin = maintenance?.allowLogin ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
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
                  const SizedBox(height: 28),

                  // Thử lại — cao 50 (>= 44), loading khi đang kiểm tra.
                  NeuButton(
                    onPressed: _checking ? null : () => _check(manual: true),
                    loading: _checking,
                    tone: NeuTones.primary,
                    height: 50,
                    semanticLabel: 'Thử lại',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          size: 18,
                          color: NeuTones.primary.onColor,
                        ),
                        const SizedBox(width: 8),
                        Text('Thử lại', style: NeuText.button16Ink),
                      ],
                    ),
                  ),

                  // When allowLogin=true the admin wants users to still be
                  // able to log in (e.g. for emergency access).
                  if (allowLogin) ...[
                    const SizedBox(height: 14),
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
    );
  }
}
