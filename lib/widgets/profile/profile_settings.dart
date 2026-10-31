import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

class ProfileSectionLabel extends StatelessWidget {
  final String label;

  const ProfileSectionLabel(this.label, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.3,
        ),
      );
}

class ProfileSettingsGroup extends StatelessWidget {
  final List<ProfileSettingItem> items;

  const ProfileSettingsGroup({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    // Nhóm cài đặt — neu card trắng r24. Material trong suốt bo góc để
    // ripple của ListTile hiện trên nền card (không bị card che).
    return NeuCard(
      radius: NeuRadius.listItem,
      depth: 5,
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NeuRadius.listItem),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: List.generate(items.length * 2 - 1, (i) {
            if (i.isOdd) {
              return const Divider(height: 1, indent: 52, endIndent: 0);
            }
            return items[i ~/ 2];
          }),
        ),
      ),
    );
  }
}

class ProfileSettingItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  /// Chữ nhỏ bên phải (vd số sao đã chấm).
  final String? trailing;

  // `isDestructive` đã bỏ: mục "Đăng xuất" giờ là NeuButton tone error
  // riêng, không còn ProfileSettingItem nào dạng destructive.
  const ProfileSettingItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    const color = AppColors.textPrimary;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
      title: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                trailing!,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amber700,
                ),
              ),
            ),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.textHint, size: 18),
        ],
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      minLeadingWidth: 0,
    );
  }
}
