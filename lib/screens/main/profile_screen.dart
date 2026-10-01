import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/plan_card.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../theme/app_colors.dart';
import '../../utils/responsive.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/neu/neu.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      // LayoutBuilder (box), không dùng SliverLayoutBuilder: constraints của
      // sliver đổi theo vị trí cuộn → dựng lại cả list mỗi frame khi cuộn.
      body: LayoutBuilder(
          builder: (context, box) => CustomScrollView(
                slivers: [
                  _ProfileHeader(),
                  // Màn rộng: danh sách căn giữa, tối đa 720px (mobile: lề 20 như cũ).
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      _hPad(box.maxWidth), 16, _hPad(box.maxWidth),
                      // +6: độ dày neu của thanh nav (chỉ mobile có bottom nav).
                      context.isWide
                          ? 32
                          : 102 + MediaQuery.of(context).padding.bottom + 16,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Gói Free/Pro + lượt AI hôm nay
                        const PlanCard(),
                        const SizedBox(height: 20),
                        // Stats row
                        _StatsRow(),
                        const SizedBox(height: 24),

                        // Bio
                        // Info card — neu trắng.
                        NeuCard(
                          radius: NeuRadius.listItem,
                          depth: 5,
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Sinh viên năm 4 ngành CNTT tại FPT University. Đam mê xây dựng sản phẩm công nghệ và khởi nghiệp.',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                        const _SectionLabel('Cài đặt tài khoản'),
                        const SizedBox(height: 8),
                        _SettingsGroup(items: [
                          _SettingItem(
                              icon: Icons.person_outline_rounded,
                              label: 'Chỉnh sửa hồ sơ',
                              onTap: () => context.push(AppRoutes.profileEdit)),
                          _SettingItem(
                              icon: Icons.lock_outline_rounded,
                              label: 'Đổi mật khẩu',
                              onTap: () => context
                                  .push(AppRoutes.profileChangePassword)),
                          _SettingItem(
                              icon: Icons.notifications_outlined,
                              label: 'Thông báo',
                              onTap: () {}),
                          _SettingItem(
                              icon: Icons.privacy_tip_outlined,
                              label: 'Quyền riêng tư',
                              onTap: () {}),
                        ]),

                        const SizedBox(height: 16),
                        const _SectionLabel('Hỗ trợ'),
                        const SizedBox(height: 8),
                        _SettingsGroup(items: [
                          _SettingItem(
                              icon: Icons.help_outline_rounded,
                              label: 'Trung tâm trợ giúp',
                              onTap: () {}),
                          _SettingItem(
                              icon: Icons.feedback_outlined,
                              label: 'Gửi phản hồi',
                              onTap: () {}),
                          _SettingItem(
                              icon: Icons.info_outline_rounded,
                              label: 'Về Snaf',
                              onTap: () {}),
                        ]),

                        const SizedBox(height: 20),
                        // Nút đăng xuất — NeuButton tone error.
                        NeuButton(
                          onPressed: () => _showLogoutDialog(context, ref),
                          tone: NeuTones.error,
                          height: 52,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.logout_rounded,
                                  size: 20, color: Colors.white),
                              const SizedBox(width: 8),
                              Text('Đăng xuất', style: NeuText.button16Ink),
                            ],
                          ),
                        ),

                        const SizedBox(height: 32),
                      ]),
                    ),
                  ),
                ],
              )),
    );
  }

  static double _hPad(double extent) =>
      extent > 720 + 40 ? (extent - 720) / 2 : 20;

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

class _ProfileHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(currentUserEmailProvider).value;
    final displayEmail = (email != null && email.isNotEmpty) ? email : '—';
    // Ưu tiên fullName từ hồ sơ sức khỏe; fallback về phần trước @ của email
    // khi hồ sơ chưa có tên (vd mới hoàn thiện hồ sơ nhưng bỏ trống họ tên).
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final fullName = profile?.fullName?.trim();
    final localPart =
        (email != null && email.contains('@')) ? email.split('@').first : '';
    final displayName = (fullName != null && fullName.isNotEmpty)
        ? fullName
        : (localPart.isNotEmpty ? localPart : 'Người dùng Snaf');
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'S';
    final isPro = ref.watch(entitlementsProvider).valueOrNull?.isPro ?? false;
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          children: [
            Container(
              decoration: const BoxDecoration(gradient: AppColors.gradient),
            ),
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1), width: 1.5),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Avatar
                        // Avatar — khối neu trắng tròn (lớp đáy M).
                        Container(
                          width: 72,
                          height: 72,
                          margin: const EdgeInsets.only(bottom: NeuDepth.m),
                          decoration: neuDeco(
                            NeuTones.mainWhite,
                            r: 36,
                            d: NeuDepth.m,
                          ),
                          child: Center(
                            child: Text(
                              initial,
                              style: GoogleFonts.inter(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  if (isPro) ...[
                                    const SizedBox(width: 8),
                                    const ProBadge(fontSize: 10),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                displayEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.75),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'FPT University',
                                  style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => context.push(AppRoutes.profileEdit),
                          icon: const Icon(Icons.edit_outlined,
                              color: Colors.white, size: 20),
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.2),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: NeuRadius.listItem,
      depth: 5,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const _StatItem(value: '3', label: 'Dự án'),
          _Vline(),
          const _StatItem(value: '128', label: 'Người theo dõi'),
          _Vline(),
          const _StatItem(value: '47', label: 'Đang theo dõi'),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;

  const _StatItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style:
                GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Vline extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 36,
        color: AppColors.border,
        margin: const EdgeInsets.symmetric(horizontal: 4),
      );
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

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

class _SettingsGroup extends StatelessWidget {
  final List<_SettingItem> items;

  const _SettingsGroup({required this.items});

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

class _SettingItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  // `isDestructive` đã bỏ: mục "Đăng xuất" giờ là NeuButton tone error
  // riêng, không còn _SettingItem nào dạng destructive.
  const _SettingItem({
    required this.icon,
    required this.label,
    required this.onTap,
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
      trailing: const Icon(Icons.chevron_right_rounded,
          color: AppColors.textHint, size: 18),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      minLeadingWidth: 0,
    );
  }
}
