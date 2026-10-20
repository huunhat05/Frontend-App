import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../data/models/health_profile.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/plan_card.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../theme/app_colors.dart';
import '../../utils/responsive.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/layout/desktop_frame.dart';
import '../../widgets/neu/neu.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      // LayoutBuilder (box), không dùng SliverLayoutBuilder: constraints của
      // sliver đổi theo vị trí cuộn → dựng lại cả list mỗi frame khi cuộn.
      body: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= _kDesktopWidth
              ? _desktopBody(context, ref)
              : CustomScrollView(
                slivers: [
                  _ProfileHeader(),
                  // Màn rộng: danh sách căn giữa, tối đa 720px (mobile: lề 20 như cũ).
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      _hPad(box.maxWidth), 16, _hPad(box.maxWidth),
                      // Mobile: shell dùng extendBody nên padding.bottom ĐÃ
                      // gồm chiều cao thanh nav — chỉ cộng thêm 16 cho thoáng
                      // (cộng nữa là cuối trang trống một mảng lớn).
                      context.isWide
                          ? 32
                          : MediaQuery.of(context).padding.bottom + 16,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Gói Free/Pro + lượt AI hôm nay
                        const PlanCard(),
                        const SizedBox(height: 20),
                        // Chuỗi ngày / kỷ lục / điểm — số thật từ GET /home.
                        const _StatsRow(),
                        const SizedBox(height: 20),
                        const _SectionLabel('Chỉ số cơ thể'),
                        const SizedBox(height: 8),
                        const _BodyCard(),

                        const SizedBox(height: 20),
                        const _SectionLabel('Tài khoản'),
                        const SizedBox(height: 8),
                        _SettingsGroup(items: _settings(context)),

                        const SizedBox(height: 20),
                        _logoutButton(context, ref),
                      ]),
                    ),
                  ),
                ],
              )),
    );
  }

  /// Bề ngang vùng nội dung từ đó dùng bố cục PC (2 cột, không header gradient
  /// tràn ngang kiểu điện thoại).
  static const double _kDesktopWidth = 760;

  List<_SettingItem> _settings(BuildContext context) => [
        _SettingItem(
            icon: Icons.person_outline_rounded,
            label: 'Chỉnh sửa hồ sơ',
            onTap: () => context.push(AppRoutes.profileEdit)),
        _SettingItem(
            icon: Icons.lock_outline_rounded,
            label: 'Đổi mật khẩu',
            onTap: () => context.push(AppRoutes.profileChangePassword)),
        _SettingItem(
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

  /// PC: cột trái là "danh thiếp" + tài khoản, cột phải là gói và chỉ số.
  Widget _desktopBody(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(
            title: 'Hồ sơ',
            subtitle: 'Tài khoản, gói đang dùng và chỉ số cơ thể của bạn.',
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _IdentityCard(),
                    const SizedBox(height: 16),
                    const _StatsRow(),
                    const SizedBox(height: 20),
                    const _SectionLabel('Tài khoản'),
                    const SizedBox(height: 8),
                    _SettingsGroup(items: _settings(context)),
                    const SizedBox(height: 20),
                    _logoutButton(context, ref),
                  ],
                ),
              ),
              const SizedBox(width: 28),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlanCard(),
                    SizedBox(height: 24),
                    _SectionLabel('Chỉ số cơ thể'),
                    SizedBox(height: 8),
                    _BodyCard(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static double _hPad(double extent) =>
      extent > 720 + 40 ? (extent - 720) / 2 : 20;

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

/// Tên / email / mục tiêu hiển thị ở đầu trang Hồ sơ.
typedef _Identity = ({
  String name,
  String email,
  String initial,
  bool isPro,
  String? goalLabel,
});

_Identity _watchIdentity(WidgetRef ref) {
  final email = ref.watch(currentUserEmailProvider).value;
  // Ưu tiên fullName từ hồ sơ sức khỏe; fallback về phần trước @ của email
  // khi hồ sơ chưa có tên (vd mới hoàn thiện hồ sơ nhưng bỏ trống họ tên).
  final profile = ref.watch(profileNotifierProvider).valueOrNull;
  final fullName = profile?.fullName?.trim();
  final localPart =
      (email != null && email.contains('@')) ? email.split('@').first : '';
  final name = (fullName != null && fullName.isNotEmpty)
      ? fullName
      : (localPart.isNotEmpty ? localPart : 'Người dùng Snaf');
  return (
    name: name,
    email: (email != null && email.isNotEmpty) ? email : '—',
    initial: name.isNotEmpty ? name[0].toUpperCase() : 'S',
    isPro: ref.watch(entitlementsProvider).valueOrNull?.isPro ?? false,
    goalLabel: profile?.goal?.label,
  );
}

/// "Danh thiếp" ở cột trái bản PC — cùng nền gradient với header mobile
/// nhưng gói trong một thẻ bo góc thay vì tràn hết bề ngang.
class _IdentityCard extends ConsumerWidget {
  const _IdentityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = _watchIdentity(ref);
    return ClipRRect(
      borderRadius: BorderRadius.circular(NeuRadius.card),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.gradient),
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                id.initial,
                style: GoogleFonts.inter(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    id.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.baloo2(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                ),
                if (id.isPro) ...[
                  const SizedBox(width: 8),
                  const ProBadge(fontSize: 10),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              id.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            if (id.goalLabel != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Mục tiêu: ${id.goalLabel}',
                  style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.profileEdit),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(
                  'Chỉnh sửa hồ sơ',
                  style: GoogleFonts.inter(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = _watchIdentity(ref);
    final displayName = id.name;
    final displayEmail = id.email;
    final initial = id.initial;
    final isPro = id.isPro;
    final goalLabel = id.goalLabel;
    return SliverAppBar(
      expandedHeight: 180,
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
                              if (goalLabel != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Mục tiêu: $goalLabel',
                                    style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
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

class _StatsRow extends ConsumerWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeSummaryProvider).valueOrNull;
    String n(int? v) => v == null ? '—' : '$v';
    return NeuCard(
      radius: NeuRadius.listItem,
      depth: 5,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          _StatItem(value: n(home?.streak.current), label: 'Chuỗi ngày'),
          _Vline(),
          _StatItem(value: n(home?.streak.best), label: 'Kỷ lục'),
          _Vline(),
          _StatItem(value: n(home?.points.total), label: 'Điểm'),
        ],
      ),
    );
  }
}

/// Chỉ số cơ thể lấy từ hồ sơ sức khỏe; chạm để sửa. Hồ sơ chưa xong → lời
/// mời hoàn thiện thay cho các ô trống.
class _BodyCard extends ConsumerWidget {
  const _BodyCard();

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _bmiLabel(double bmi) {
    if (bmi < 18.5) return 'Thiếu cân';
    if (bmi < 25) return 'Bình thường';
    if (bmi < 30) return 'Thừa cân';
    return 'Béo phì';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HealthProfile? p = ref.watch(profileNotifierProvider).valueOrNull;
    final h = p?.heightCm;
    final w = p?.weightKg;
    final Widget child;
    if (p == null || h == null || w == null || h <= 0) {
      child = Row(
        children: [
          const Icon(Icons.monitor_weight_outlined,
              size: 22, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Hoàn thiện hồ sơ để Snaf tính mục tiêu calo cho bạn.',
              style: GoogleFonts.inter(
                  fontSize: 13, color: AppColors.textSecondary, height: 1.4),
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.textHint, size: 18),
        ],
      );
    } else {
      final bmi = w / ((h / 100) * (h / 100));
      final target = p.targetWeightKg;
      final kcal = p.targets?.calories;
      child = Column(
        children: [
          Row(
            children: [
              _StatItem(value: '${_num(w)} kg', label: 'Cân nặng'),
              _Vline(),
              _StatItem(value: '${_num(h)} cm', label: 'Chiều cao'),
              _Vline(),
              _StatItem(value: bmi.toStringAsFixed(1), label: 'BMI'),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          _BodyLine(
            icon: Icons.monitor_weight_outlined,
            label: 'Phân loại BMI',
            value: _bmiLabel(bmi),
          ),
          const SizedBox(height: 8),
          _BodyLine(
            icon: Icons.local_fire_department_outlined,
            label: 'Mục tiêu calo',
            value: kcal != null ? '${kcal.toStringAsFixed(0)} kcal/ngày' : '—',
          ),
          if (target != null) ...[
            const SizedBox(height: 8),
            _BodyLine(
              icon: Icons.flag_outlined,
              label: 'Cân nặng mục tiêu',
              value: '${_num(target)} kg',
            ),
          ],
          if (p.activityLevel != null) ...[
            const SizedBox(height: 8),
            _BodyLine(
              icon: Icons.directions_run_rounded,
              label: 'Mức vận động',
              value: p.activityLevel!.label,
            ),
          ],
        ],
      );
    }
    return Semantics(
      button: true,
      label: 'Chỉnh sửa chỉ số cơ thể',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push(AppRoutes.profileEdit),
        child: NeuCard(
          radius: NeuRadius.listItem,
          depth: 5,
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

class _BodyLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _BodyLine(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label,
              style: GoogleFonts.inter(
                  fontSize: 13, color: AppColors.textSecondary)),
        ),
        Text(value,
            style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary)),
      ],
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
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
