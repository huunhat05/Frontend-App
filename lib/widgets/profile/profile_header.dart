import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../pro/pro_badge.dart';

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

const double _kHeaderExpanded = 180;
const double _kHeaderCollapsed = 56;

/// Header thu gọn theo cuộn (180 → 56 + status bar). Phần đầy đủ (avatar lớn,
/// tên, email, mục tiêu) mờ dần + trôi lên; thanh gọn (avatar nhỏ + tên + nút
/// sửa) hiện dần ở nửa sau — không cắt xén nội dung khi khung co lại. Bo góc
/// và bóng đổi theo mức thu gọn.
class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _ProfileHeaderDelegate(
        id: _watchIdentity(ref),
        topInset: MediaQuery.paddingOf(context).top,
        onEdit: () => context.push(AppRoutes.profileEdit),
      ),
    );
  }
}

class _ProfileHeaderDelegate extends SliverPersistentHeaderDelegate {
  final _Identity id;
  final double topInset;
  final VoidCallback onEdit;

  _ProfileHeaderDelegate({
    required this.id,
    required this.topInset,
    required this.onEdit,
  });

  @override
  double get maxExtent => topInset + _kHeaderExpanded;

  @override
  double get minExtent => topInset + _kHeaderCollapsed;

  @override
  bool shouldRebuild(covariant _ProfileHeaderDelegate old) =>
      old.id != id || old.topInset != topInset;

  static double _clamp01(double v) => v.clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    const range = _kHeaderExpanded - _kHeaderCollapsed;
    final t = _clamp01(shrinkOffset / range); // 0 = mở rộng, 1 = thu gọn
    final radius = 28 * (1 - t);
    final fullOpacity = _clamp01(1 - t * 1.6);
    final compactOpacity = _clamp01((t - 0.35) / 0.5);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
        boxShadow: t >= 1
            ? const [
                BoxShadow(
                  color: AppColors.violet900A22,
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.gradient),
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
            Positioned(
              bottom: -70,
              left: -40,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            // Đầy đủ: cao cố định 180, căn giữa dọc; trôi lên + mờ dần.
            if (fullOpacity > 0 && t <= 0.65)
              Positioned(
                top: topInset,
                left: 0,
                right: 0,
                height: _kHeaderExpanded,
                child: Opacity(
                  opacity: fullOpacity,
                  child: Transform.translate(
                    offset: Offset(0, -range * t * 0.35),
                    child: Transform.scale(
                      scale: 1 - 0.06 * t,
                      alignment: Alignment.topCenter,
                      child: _buildFull(),
                    ),
                  ),
                ),
              ),
            // Thu gọn: một hàng trong 56px, hiện dần ở nửa sau.
            if (compactOpacity > 0)
              Positioned(
                top: topInset,
                left: 0,
                right: 0,
                height: _kHeaderCollapsed,
                child: Opacity(
                  opacity: compactOpacity,
                  child: Transform.translate(
                    offset: Offset(0, (1 - compactOpacity) * 8),
                    child: _buildCompact(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFull() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.25),
                  spreadRadius: 4,
                ),
                const BoxShadow(
                  color: AppColors.violetNightA25,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Text(
              id.initial,
              style: GoogleFonts.baloo2(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        id.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.baloo2(
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.track_changes_rounded,
                            size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Mục tiêu: ${id.goalLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Căn lệch lên so với tâm, như webapp.
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 38),
              child: _EditButton(visualSize: 44, onTap: onEdit),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Text(
              id.initial,
              style: GoogleFonts.baloo2(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              id.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.baloo2(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          if (id.isPro) ...[
            const SizedBox(width: 10),
            const ProBadge(fontSize: 9),
          ],
          const SizedBox(width: 10),
          _EditButton(visualSize: 38, onTap: onEdit),
        ],
      ),
    );
  }
}

/// Nút sửa hồ sơ: ô trong mờ [visualSize], vùng chạm tối thiểu 44.
class _EditButton extends StatelessWidget {
  final double visualSize;
  final VoidCallback onTap;

  const _EditButton({required this.visualSize, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Chỉnh sửa hồ sơ',
      child: Tooltip(
        message: 'Chỉnh sửa hồ sơ',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: visualSize,
                height: visualSize,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(visualSize / 3.2),
                ),
                child: Icon(Icons.edit_outlined,
                    color: Colors.white, size: visualSize >= 44 ? 20 : 18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
