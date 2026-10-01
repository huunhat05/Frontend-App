import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../pro/pro_badge.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'curved_nav_bar.dart';

/// Thanh điều hướng dọc cho màn rộng (web/tablet/desktop), thay cho
/// [CurvedNavBar] ở mobile.
///
/// Dùng CÙNG quy ước chỉ số 0..4 như [CurvedNavBar]:
///   0=home  1=stats  2=camera  3=messages  4=profile
/// nên MainShell tái sử dụng nguyên logic điều hướng.
///
/// [extended] = true → hiện nhãn (desktop); false → chỉ icon (tablet).
class SideNavBar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool extended;

  const SideNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.extended,
  });

  static const double extendedWidth = 250;
  static const double compactWidth = 92;

  // Thứ tự hiển thị trong sidebar (profile nằm riêng ở đáy).
  // (navIndex, svg, label)
  static final _items = <(int, String, String)>[
    (0, kNavSlotSvgs[0], 'Trang chủ'),
    (1, kNavSlotSvgs[1], 'Thống kê'),
    (3, kNavSlotSvgs[2], 'AI Coach'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = extended ? extendedWidth : compactWidth;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: NeuTones.mainWhite.base,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33C9BEDD),
            offset: Offset(4, 0),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 18 : 12,
            vertical: 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Brand(extended: extended),
              const SizedBox(height: 28),
              _CaptureButton(
                extended: extended,
                onTap: () => onTap(2),
              ),
              const SizedBox(height: 20),
              for (final item in _items) ...[
                _NavItem(
                  svg: item.$2,
                  label: item.$3,
                  selected: currentIndex == item.$1,
                  extended: extended,
                  onTap: () => onTap(item.$1),
                ),
                const SizedBox(height: 10),
              ],
              const Spacer(),
              _ProUpsell(extended: extended),
              _UserTile(
                extended: extended,
                selected: currentIndex == 4,
                onTap: () => onTap(4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  final bool extended;
  const _Brand({required this.extended});

  @override
  Widget build(BuildContext context) {
    final mark = NeuSurface(
      tone: NeuTones.violet,
      radius: 16,
      depth: NeuDepth.m,
      width: 44,
      height: 44,
      child: Center(
        child: Text(
          'S',
          style: GoogleFonts.baloo2(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: NeuTones.violet.onColor,
          ),
        ),
      ),
    );
    if (!extended) return Center(child: mark);
    return Row(
      children: [
        mark,
        const SizedBox(width: 12),
        Text('Snaf', style: NeuText.heading26),
      ],
    );
  }
}

/// CTA "Chụp món ăn" — tương ứng nút camera FAB ở mobile.
class _CaptureButton extends StatelessWidget {
  final bool extended;
  final VoidCallback onTap;

  const _CaptureButton({required this.extended, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return NeuButton(
      onPressed: onTap,
      tone: NeuTones.violet,
      height: 52,
      semanticLabel: kNavLabels[2],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_a_photo_rounded,
              size: 22, color: NeuTones.violet.onColor),
          if (extended) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Chụp món ăn',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.baloo2(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: NeuTones.violet.onColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  final String svg;
  final String label;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  const _NavItem({
    required this.svg,
    required this.label,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final content = Row(
      mainAxisAlignment:
          widget.extended ? MainAxisAlignment.start : MainAxisAlignment.center,
      children: [
        SvgPicture.string(widget.svg, width: 32, height: 32),
        if (widget.extended) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.baloo2(
                fontSize: 16,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? NeuTones.violet.onColor
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: selected
              // Đang chọn: khối lõm (inset) — giống trạng thái nhấn của neu.
              ? NeuSurface(
                  tone: NeuTones.mainWhite,
                  radius: 20,
                  depth: NeuDepth.s,
                  inset: true,
                  height: 52,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: content,
                  ),
                )
              : AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _hover
                        ? NeuTones.violet.base.withValues(alpha: 0.35)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}

/// Avatar + tên người dùng ở đáy sidebar; bấm để mở tab Profile.
class _UserTile extends ConsumerWidget {
  final bool extended;
  final bool selected;
  final VoidCallback onTap;

  const _UserTile({
    required this.extended,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(currentUserEmailProvider).value;
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final fullName = profile?.fullName?.trim();
    final localPart =
        (email != null && email.contains('@')) ? email.split('@').first : '';
    final displayName = (fullName != null && fullName.isNotEmpty)
        ? fullName
        : (localPart.isNotEmpty ? localPart : 'Người dùng Snaf');
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'S';

    final avatar = Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.gradient,
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: GoogleFonts.baloo2(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );

    final content = Row(
      mainAxisAlignment:
          extended ? MainAxisAlignment.start : MainAxisAlignment.center,
      children: [
        avatar,
        if (extended) ...[
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (email != null && email.isNotEmpty)
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      selected: selected,
      label: kNavLabels[4],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: NeuSurface(
            tone: NeuTones.mainWhite,
            radius: 22,
            depth: NeuDepth.s,
            inset: selected,
            height: 60,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 0),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Ô mời nâng cấp ở đáy sidebar (chỉ gói Free). Tablet (thu gọn) chỉ hiện icon.
class _ProUpsell extends ConsumerWidget {
  final bool extended;
  const _ProUpsell({required this.extended});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(entitlementsProvider).valueOrNull;
    if (e == null || e.isPro) return const SizedBox.shrink();
    void open() => GoRouter.of(context).push(AppRoutes.pro);

    if (!extended) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Center(
          child: Tooltip(
            message: 'Nâng cấp Snaf Pro',
            child: InkWell(
              onTap: open,
              borderRadius: BorderRadius.circular(16),
              child: const ProIconTile(size: 44),
            ),
          ),
        ),
      );
    }

    final photo = e.photoAnalysis;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: const Color(0xFFF6F0FF),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProBadge(fontSize: 10),
                const SizedBox(height: 8),
                Text(
                  'Nâng cấp Snaf Pro',
                  style: GoogleFonts.baloo2(fontSize: 15, fontWeight: FontWeight.w700, color: ProColors.ink),
                ),
                Text(
                  'Còn ${photo.remaining}/${photo.limit} lượt chụp AI hôm nay',
                  style: GoogleFonts.inter(fontSize: 11.5, color: ProColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
