import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

/// Vỏ dialog neu dùng chung cho Update/Announcement: Dialog trong suốt bọc
/// NeuCard trắng r28, icon box neu nhạt, tiêu đề Baloo 2.
class NeuDialogShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final List<Widget> actions;
  final NeuTone iconTone;
  final Color iconColor;

  const NeuDialogShell({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.iconTone = NeuTones.primarySoft,
    this.iconColor = AppColors.primary,
  });

  static const _messageStyle = TextStyle(
    fontSize: 14,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: NeuCard(
        raised: true,
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: NeuSurface(
                tone: iconTone,
                radius: 18,
                depth: NeuDepth.m,
                width: 56,
                height: 56,
                child: Icon(icon, size: 28, color: iconColor),
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: NeuText.heading18, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    message!,
                    style: _messageStyle,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            ...actions,
          ],
        ),
      ),
    );
  }
}
