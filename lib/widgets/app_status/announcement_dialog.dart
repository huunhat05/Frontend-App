import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';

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

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(
          Icons.campaign_rounded,
          size: 28,
          color: AppColors.primary,
        ),
      ),
      title: Text(
        announcement.title ?? 'Thông báo',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        textAlign: TextAlign.center,
      ),
      content: announcement.message != null && announcement.message!.isNotEmpty
          ? Text(
              announcement.message!,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            )
          : null,
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // "Close" is the primary action — always visible.
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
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
                'Đã hiểu',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            // Optional "See more" link when actionUrl is provided.
            if (hasActionUrl) ...[
              const SizedBox(height: 8),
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
        ),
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
