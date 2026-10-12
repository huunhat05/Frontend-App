import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_status.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'neu_dialog_shell.dart';

/// Dialog shown when [Announcement.hasAnnouncement] is true.
///
/// Việc có hiện hay không (đã đăng nhập, chưa bị ẩn) do nơi gọi quyết định.
/// Dialog pop về `true` khi người dùng tick "Không hiển thị lại" rồi đóng;
/// `false`/`null` (bấm ra ngoài) nghĩa là chỉ đóng lần này.
class AnnouncementDialog extends StatefulWidget {
  final Announcement announcement;

  const AnnouncementDialog({super.key, required this.announcement});

  @override
  State<AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<AnnouncementDialog> {
  bool _dontShowAgain = false;

  @override
  Widget build(BuildContext context) {
    final announcement = widget.announcement;
    final hasActionUrl =
        announcement.actionUrl != null && announcement.actionUrl!.isNotEmpty;

    return NeuDialogShell(
      icon: Icons.campaign_rounded,
      title: announcement.title ?? 'Thông báo',
      message: announcement.message != null && announcement.message!.isNotEmpty
          ? announcement.message!
          : null,
      actions: [
        // Tick để không hiện lại thông báo này (thông báo mới vẫn hiện).
        Semantics(
          checked: _dontShowAgain,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _dontShowAgain = !_dontShowAgain),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: Checkbox(
                      value: _dontShowAgain,
                      activeColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      onChanged: (v) =>
                          setState(() => _dontShowAgain = v ?? false),
                    ),
                  ),
                  const Flexible(
                    child: Text(
                      'Không hiển thị lại thông báo này',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // "Close" is the primary action — always visible.
        NeuButton(
          onPressed: () => Navigator.of(context).pop(_dontShowAgain),
          tone: NeuTones.primary,
          height: 48,
          child: Text('Đóng', style: NeuText.button16Ink),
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
