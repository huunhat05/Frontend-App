import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/entitlements.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'pro_badge.dart';
import 'quota_meter.dart';

/// Thẻ gói hiện tại ở tab Hồ sơ: Free → lượt AI hôm nay + nút nâng cấp;
/// Pro → hạn dùng + nút quản lý gói. Ẩn khi chưa tải được gói.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(entitlementsProvider).valueOrNull;
    if (e == null) return const SizedBox.shrink();
    return e.isPro ? _ProPlan(e: e) : _FreePlan(e: e);
  }
}

class _FreePlan extends StatelessWidget {
  final Entitlements e;
  const _FreePlan({required this.e});

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      raised: true,
      radius: NeuRadius.listItem,
      depth: 5,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Gói Free',
                  style: GoogleFonts.baloo2(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ProColors.ink)),
              const SizedBox(width: 8),
              Text('· lượt AI hôm nay',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, color: ProColors.muted)),
            ],
          ),
          const SizedBox(height: 14),
          QuotaMeter(
              icon: Icons.photo_camera_rounded,
              label: 'Chụp ảnh AI',
              quota: e.photoAnalysis),
          const SizedBox(height: 12),
          QuotaMeter(
              icon: Icons.restaurant_menu_rounded,
              label: 'Gợi ý món',
              quota: e.suggestion),
          const SizedBox(height: 12),
          QuotaMeter(
              icon: Icons.forum_rounded, label: 'AI Coach', quota: e.coach),
          const SizedBox(height: 16),
          const _UpgradeButton(label: 'Nâng cấp Snaf Pro'),
        ],
      ),
    );
  }
}

class _UpgradeButton extends StatelessWidget {
  final String label;
  const _UpgradeButton({required this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: ProColors.gradient,
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
                color: AppColors.purple500A20, blurRadius: 14, offset: Offset(0, 6))
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => context.push(AppRoutes.pro),
            child: SizedBox(
              height: 50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.baloo2(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProPlan extends StatelessWidget {
  final Entitlements e;
  const _ProPlan({required this.e});

  @override
  Widget build(BuildContext context) {
    final until = e.expiresAt != null
        ? DateFormat('dd/MM/yyyy').format(e.expiresAt!)
        : '—';
    final daysLeft = e.expiresAt == null
        ? null
        : e.expiresAt!.difference(DateTime.now()).inDays + 1;
    final expiringSoon = daysLeft != null && daysLeft <= 7;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [AppColors.proTintViolet, AppColors.proTintAmber]),
          borderRadius: BorderRadius.circular(NeuRadius.listItem),
          border: Border.all(color: AppColors.proBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(NeuRadius.listItem),
          onTap: () => context.push(AppRoutes.pro),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const ProIconTile(
                    icon: Icons.workspace_premium_rounded, size: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Snaf Pro',
                              style: GoogleFonts.baloo2(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: ProColors.ink)),
                        ],
                      ),
                      Text(
                        expiringSoon
                            ? 'Còn $daysLeft ngày · hết hạn $until'
                            : 'Hiệu lực đến $until',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: expiringSoon
                              ? AppColors.amber700
                              : ProColors.muted,
                          fontWeight:
                              expiringSoon ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(expiringSoon ? 'Gia hạn' : 'Chi tiết',
                    style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: ProColors.violet)),
                const Icon(Icons.chevron_right_rounded,
                    color: ProColors.violet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
