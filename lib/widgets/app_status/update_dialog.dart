import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'neu_dialog_shell.dart';

/// Dialog hiện khi [UpdateInfo.hasUpdate] là true.
///
/// Khi [UpdateInfo.forceUpdate] là true, dialog KHÔNG thể đóng:
///   • [PopScope] chặn cử chỉ back của hệ thống.
///   • Nơi gọi đặt [barrierDismissible] = false.
///   • Không render nút "bỏ qua".
class UpdateDialog extends StatelessWidget {
  final UpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  @override
  Widget build(BuildContext context) {
    final isForce = updateInfo.forceUpdate;

    return PopScope(
      // Chặn nút back khi bắt buộc cập nhật.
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
          NeuButton(
            onPressed: () => _launchUpdate(updateInfo.updateUrl),
            tone: NeuTones.primary,
            height: 48,
            child: Text('Cập nhật ngay', style: NeuText.button16Ink),
          ),

          // Nút "Để sau" chỉ hiện với bản cập nhật tùy chọn.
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

  /// Mở URL cập nhật mà không chặn bởi [canLaunchUrl], để nút không bao giờ
  /// im lặng không làm gì — quan trọng khi [forceUpdate] là true và dialog
  /// không còn lối thoát nào khác.
  Future<void> _launchUpdate(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Bỏ qua lỗi mở link — link store có thể vẫn mở được ở cấp OS
      // dù plugin ném exception.
    }
  }
}
