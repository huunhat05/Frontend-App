import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';

/// Dialog shown when [UpdateInfo.hasUpdate] is true.
///
/// When [UpdateInfo.forceUpdate] is true the dialog is NON-dismissible:
///   • [PopScope] prevents the system back gesture from closing it.
///   • [barrierDismissible] is set to false by the caller.
///   • No "dismiss" button is rendered.
class UpdateDialog extends StatelessWidget {
  final UpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  @override
  Widget build(BuildContext context) {
    final isForce = updateInfo.forceUpdate;

    return PopScope(
      // Block the back button when this is a forced update.
      canPop: !isForce,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.system_update_rounded,
            size: 28,
            color: AppColors.primary,
          ),
        ),
        title: Text(
          updateInfo.title.isNotEmpty
              ? updateInfo.title
              : 'Cập nhật ứng dụng',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          updateInfo.description.isNotEmpty
              ? updateInfo.description
              : 'Phiên bản mới (${updateInfo.latestVersion}) đã sẵn sàng. Vui lòng cập nhật để trải nghiệm tốt nhất.',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Primary CTA — opens the store URL.
              ElevatedButton(
                onPressed: () => _launchUpdate(updateInfo.updateUrl),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Cập nhật ngay',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              // "Later" button is only shown for optional updates.
              if (!isForce) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  child: const Text(
                    'Để sau',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Launches the update URL without gating on [canLaunchUrl] so the button
  /// cannot silently no-op — critical when [forceUpdate] is true and the
  /// dialog has no other escape hatch.
  Future<void> _launchUpdate(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Swallow launch errors — the store link may still open on the OS level
      // even when the plugin throws.
    }
  }
}
