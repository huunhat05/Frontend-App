import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/review_provider.dart';
import '../../widgets/pro/plan_card.dart';
import '../../widgets/profile/profile_body.dart';
import '../../widgets/profile/profile_header.dart';
import '../../widgets/profile/profile_settings.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/review/review_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const ProfileHeader(),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20, 16, 20,
              // Shell dùng extendBody nên padding.bottom ĐÃ gồm chiều cao
              // thanh nav — chỉ cộng thêm 16 cho thoáng (cộng nữa là cuối
              // trang trống một mảng lớn).
              MediaQuery.of(context).padding.bottom + 16,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Gói Free/Pro + lượt AI hôm nay
                const PlanCard(),
                const SizedBox(height: 20),
                // Chuỗi ngày / kỷ lục / điểm — số thật từ GET /home.
                const ProfileStatsRow(),
                const SizedBox(height: 20),
                const ProfileSectionLabel('Chỉ số cơ thể'),
                const SizedBox(height: 8),
                const ProfileBodyCard(),

                const SizedBox(height: 20),
                const ProfileSectionLabel('Tài khoản'),
                const SizedBox(height: 8),
                ProfileSettingsGroup(items: _settings(context, ref.watch(myReviewRatingProvider))),

                const SizedBox(height: 20),
                _logoutButton(context, ref),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  List<ProfileSettingItem> _settings(BuildContext context, int? reviewRating) => [
        ProfileSettingItem(
            icon: Icons.person_outline_rounded,
            label: 'Chỉnh sửa hồ sơ',
            onTap: () => context.push(AppRoutes.profileEdit)),
        ProfileSettingItem(
            icon: Icons.lock_outline_rounded,
            label: 'Đổi mật khẩu',
            onTap: () => context.push(AppRoutes.profileChangePassword)),
        ProfileSettingItem(
            icon: Icons.star_rounded,
            label: 'Đánh giá Snaf',
            trailing: reviewRating == null ? null : '$reviewRating★',
            onTap: () => showReviewSheet(context)),
        ProfileSettingItem(
            icon: Icons.info_outline_rounded,
            label: 'Về Snaf',
            onTap: () => _showAboutDialog(context)),
      ];

  // Nút đăng xuất — NeuButton tone error.
  Widget _logoutButton(BuildContext context, WidgetRef ref) => NeuButton(
        onPressed: () => _showLogoutDialog(context, ref),
        tone: NeuTones.error,
        height: 52,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.logout_rounded, size: 20, color: NeuTones.error.onColor),
            const SizedBox(width: 8),
            Text('Đăng xuất', style: NeuText.button16Ink),
          ],
        ),
      );

  Future<void> _showAboutDialog(BuildContext context) async {
    String version = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = 'Phiên bản ${info.version} (${info.buildNumber})\n';
    } catch (_) {
      // Không đọc được version → chỉ hiện mô tả.
    }
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => NeuDialogShell(
        icon: Icons.restaurant_rounded,
        title: 'Snaf',
        message: '${version}Chụp món ăn, AI tính calo và dinh dưỡng, '
            'theo dõi mục tiêu mỗi ngày.',
        actions: [
          NeuButton(
            onPressed: () => Navigator.pop(ctx),
            tone: NeuTones.violetPink,
            height: 48,
            child: Text('Đóng', style: NeuText.button16Ink),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => NeuDialogShell(
        icon: Icons.logout_rounded,
        iconTone: NeuTones.errorSoft,
        iconColor: AppColors.error,
        title: 'Đăng xuất?',
        message: 'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản?',
        actions: [
          NeuButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(authNotifierProvider.notifier).logout();
            },
            tone: NeuTones.error,
            height: 48,
            child: Text('Đăng xuất', style: NeuText.button16Ink),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              minimumSize: const Size(double.infinity, 44),
            ),
            child: Text('Hủy',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}
