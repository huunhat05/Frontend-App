import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'neu_dialog_shell.dart';

/// Dialog shown when [Announcement.hasAnnouncement] is true.
///
/// Deduplication (once-per-day-per-id) is enforced by the caller before this
/// widget is ever instantiated, so this widget only handles presentation.
class AnnouncementDialog extends StatelessWidget {
  final Announcement announcement;

  const AnnouncementDialog({super.key, required this.announcement});

  @override
  Widget build(BuildContext context) {
    final hasActionUrl =
        announcement.actionUrl != null && announcement.actionUrl!.isNotEmpty;

    return NeuDialogShell(
      icon: Icons.campaign_rounded,
      title: announcement.title ?? 'Thông báo',
      message: announcement.message != null && announcement.message!.isNotEmpty
          ? announcement.message!
          : null,
      actions: [
        // "Close" is the primary action — always visible.
        NeuButton(
          onPressed: () => Navigator.of(context).pop(),
          tone: NeuTones.primary,
          height: 48,
          child: Text('Đã hiểu', style: NeuText.button16Ink),
        ),

        // Optional "See more" link when actionUrl is provided.
        if (hasActionUrl) ...[
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => _launchActionUrl(announcement.actionUrl!),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size(double.infinity, 44),
            ),
            child: const Text(
              'Xem thêm',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _launchActionUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Swallow errors — best-effort link.
    }
  }
}
