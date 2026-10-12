import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/billing.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../widgets/pro/pro_features.dart';
import 'pro_widgets.dart';

/// Bước 3/3: thanh toán thành công.
class PaymentSuccessScreen extends ConsumerWidget {
  final BillingCycle? cycle;

  const PaymentSuccessScreen({super.key, this.cycle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(entitlementsProvider).valueOrNull;
    final until = e?.expiresAt != null
        ? DateFormat('dd/MM/yyyy').format(e!.expiresAt!)
        : null;
    final wide = MediaQuery.sizeOf(context).width >= kProWideBreakpoint;

    // Màn này thay cả stack (context.go) nên back hệ thống sẽ thoát app → đưa về Home.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(AppRoutes.mainHome);
      },
      child: ProScaffold(
        title: 'Hoàn tất',
        showBack: false,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                      width: wide ? 420 : null,
                      child: const CheckoutSteps(current: 2)),
                  SizedBox(height: wide ? 40 : 28),
                  const Center(child: _CelebrateBadge()),
                  const SizedBox(height: 22),
                  Text('Chào mừng bạn đến Snaf Pro!',
                      textAlign: TextAlign.center, style: NeuText.heading26),
                  const SizedBox(height: 8),
                  Text(
                    [
                      if (cycle != null) cycle!.label,
                      if (until != null) 'hiệu lực đến $until',
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style:
                        GoogleFonts.inter(fontSize: 14, color: ProColors.muted),
                  ),
                  const SizedBox(height: 24),
                  NeuCard(
                    raised: true,
                    radius: 24,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Đã mở khoá',
                            style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ProColors.muted)),
                        const SizedBox(height: 6),
                        for (final (icon, text) in proHighlights)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(icon, size: 18, color: ProColors.violet),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(text,
                                      style: GoogleFonts.inter(
                                          fontSize: 13.5,
                                          color: ProColors.ink)),
                                ),
                                const Icon(Icons.check_circle_rounded,
                                    size: 18, color: Color(0xFF0A8A60)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  NeuButton(
                    onPressed: () => context.go(AppRoutes.mainHome),
                    tone: NeuTones.violet,
                    height: 54,
                    child: Text('Bắt đầu dùng Pro',
                        style: NeuText.button16Ink
                            .copyWith(color: NeuTones.violet.onColor)),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => context.go(AppRoutes.mainProfile),
                    child: Text('Xem gói của tôi',
                        style: GoogleFonts.inter(color: ProColors.muted)),
                  ),
                  const SizedBox(height: 8),
                  const ProNote(
                    icon: Icons.manage_accounts_outlined,
                    text: 'Xem hạn dùng và lượt AI hôm nay trong mục Hồ sơ.',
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

class _CelebrateBadge extends StatelessWidget {
  const _CelebrateBadge();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (_, v, child) =>
          Transform.scale(scale: .4 + .6 * v, child: child),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ProColors.violet.withValues(alpha: .08),
            ),
          ),
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ProColors.violet.withValues(alpha: .12),
            ),
          ),
          const ProIconTile(icon: Icons.workspace_premium_rounded, size: 76),
        ],
      ),
    );
  }
}
