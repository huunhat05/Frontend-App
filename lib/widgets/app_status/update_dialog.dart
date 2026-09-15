import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'neu_dialog_shell.dart';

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
      child: NeuDialogShell(
        icon: Icons.system_update_rounded,
        title: updateInfo.title.isNotEmpty
            ? updateInfo.title
            : 'Cập nhật ứng dụng',
        message: updateInfo.description.isNotEmpty
            ? updateInfo.description
            : 'Phiên bản mới (${updateInfo.latestVersion}) đã sẵn sàng. Vui lòng cập nhật để trải nghiệm tốt nhất.',
        actions: [
          // Primary CTA — opens the store URL.
          NeuButton(
            onPressed: () => _launchUpdate(updateInfo.updateUrl),
            tone: NeuTones.primary,
            height: 48,
            child: Text('Cập nhật ngay', style: NeuText.button16Ink),
          ),

          // "Later" button is only shown for optional updates.
          if (!isForce) ...[
            const SizedBox(height: 4),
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
