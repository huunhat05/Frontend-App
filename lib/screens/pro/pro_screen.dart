import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/billing.dart';
import '../../data/models/entitlements.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../widgets/pro/pro_features.dart';
import '../../widgets/pro/quota_meter.dart';
import 'pro_widgets.dart';

/// Trang giới thiệu & chọn gói Pro (bước 1/3).
///
/// 1 cột, thanh CTA dính đáy.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  BillingCycle _cycle = BillingCycle.yearly;

  void _continue() =>
      context.push('${AppRoutes.proCheckout}?cycle=${_cycle.apiValue}');

  @override
  Widget build(BuildContext context) {
    final e = ref.watch(entitlementsProvider).valueOrNull;
    final rows = proFeatureRows(e);
    final pricing = ref.watch(planPricingProvider).valueOrNull ?? PlanPricing.fallback;
    final offer = pricing.firstPurchaseDiscountPercent;
    final price = pricing[_cycle];

    final ctaLabel = e?.isPro == true ? 'Gia hạn Pro' : 'Tiếp tục';

    return ProScaffold(
      title: 'Snaf Pro',
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Hero(),
            if (e != null && e.isPro) ...[
              const SizedBox(height: 20),
              _CurrentProCard(e: e),
            ],
            const SizedBox(height: 24),
            const ProSectionTitle('Chọn gói'),
            if (offer != null) ...[
              _FirstPurchaseBanner(
                percent: offer,
                selected: _cycle == BillingCycle.monthly,
                onSelect: () => setState(() => _cycle = BillingCycle.monthly),
              ),
              const SizedBox(height: 12),
            ],
            _PlanPicker(
              pricing: pricing,
              cycle: _cycle,
              onChanged: (c) => setState(() => _cycle = c),
            ),
            const SizedBox(height: 24),
            const ProSectionTitle('Free và Pro khác gì?'),
            ProComparisonTable(rows: rows),
            if (e != null && !e.isPro) ...[
              const SizedBox(height: 24),
              const ProSectionTitle('Hôm nay bạn đã dùng'),
              _UsageCard(e: e),
            ],
            const SizedBox(height: 24),
            const ProSectionTitle('Câu hỏi thường gặp'),
            const _Faq(),
          ],
        ),
      ),
      bottomBar: ProBottomBar(
        caption: _cycle.label,
        amount: formatVnd(price.amount),
        button: NeuButton(
          onPressed: _continue,
          tone: NeuTones.violet,
          height: 52,
          child: Text(ctaLabel, style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        const ProIconTile(size: 64),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Ăn uống khoa học\n', style: NeuText.heading26.copyWith(fontSize: 28)),
            TextSpan(
              text: 'cùng AI không giới hạn',
              style: NeuText.heading26.copyWith(
                fontSize: 28,
                foreground: Paint()
                  ..shader = ProColors.gradient.createShader(const Rect.fromLTWH(0, 0, 360, 40)),
              ),
            ),
          ]),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          'Chụp mọi bữa ăn, hỏi AI Coach thoải mái và xem lại toàn bộ hành trình của bạn.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 14.5, height: 1.55, color: ProColors.muted),
        ),
      ],
    );
  }
}

class _PlanPicker extends StatelessWidget {
  final PlanPricing pricing;
  final BillingCycle cycle;
  final ValueChanged<BillingCycle> onChanged;

  const _PlanPicker({required this.pricing, required this.cycle, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in const [BillingCycle.yearly, BillingCycle.monthly]) ...[
          PlanOptionCard(price: pricing[c], selected: c == cycle, onTap: () => onChanged(c)),
          if (c == BillingCycle.yearly) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// Băng ưu đãi lần nạp đầu — chạm để chọn ngay gói tháng. Ẩn khi admin tắt
/// hoặc user đã từng nạp.
class _FirstPurchaseBanner extends StatelessWidget {
  final int percent;
  final bool selected;
  final VoidCallback onSelect;

  const _FirstPurchaseBanner({required this.percent, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onSelect,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.pink100, AppColors.proTintViolet]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.proPinkBorder),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: kPromoPink, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.local_offer_rounded, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Giảm $percent% gói tháng cho lần nạp đầu',
                            style: GoogleFonts.baloo2(
                                fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.pink800)),
                        Text(
                          selected
                              ? 'Đã chọn gói tháng, ưu đãi tự áp dụng khi thanh toán'
                              : 'Chạm để chọn gói tháng',
                          style: GoogleFonts.inter(fontSize: 12, color: ProColors.muted),
                        ),
                      ],
                    ),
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

class _CurrentProCard extends StatelessWidget {
  final Entitlements e;
  const _CurrentProCard({required this.e});

  @override
  Widget build(BuildContext context) {
    final until = e.expiresAt != null ? DateFormat('dd/MM/yyyy').format(e.expiresAt!) : '—';
    final daysLeft = e.expiresAt?.difference(DateTime.now()).inDays;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.proTintViolet, AppColors.proTintAmber]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.proBorder),
      ),
      child: Row(
        children: [
          const ProIconTile(icon: Icons.workspace_premium_rounded, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bạn đang là thành viên Pro',
                    style: GoogleFonts.baloo2(fontSize: 17, fontWeight: FontWeight.w700, color: ProColors.ink)),
                Text(
                  'Hiệu lực đến $until${daysLeft != null ? ' · còn ${daysLeft + 1} ngày' : ''}',
                  style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UsageCard extends StatelessWidget {
  final Entitlements e;
  const _UsageCard({required this.e});

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: 24,
      depth: 5,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          QuotaMeter(icon: Icons.photo_camera_rounded, label: 'Chụp ảnh AI', quota: e.photoAnalysis),
          const SizedBox(height: 14),
          QuotaMeter(icon: Icons.restaurant_menu_rounded, label: 'Gợi ý món', quota: e.suggestion),
          const SizedBox(height: 14),
          QuotaMeter(icon: Icons.forum_rounded, label: 'AI Coach', quota: e.coach),
        ],
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq();

  static const _items = [
    ('Huỷ gói thế nào?',
        'Chuyển khoản/ví: gói không tự gia hạn, hết hạn thì tự về Free. Google Play/App Store: huỷ trong mục Gói đăng ký của store, vẫn dùng Pro tới hết kỳ đã trả.'),
    ('Hết Pro thì dữ liệu có mất không?',
        'Không. Toàn bộ nhật ký vẫn được giữ, chỉ là gói Free xem được 30 ngày gần nhất. Nâng cấp lại là xem được hết.'),
    ('Pro có giới hạn không?',
        'Có một mức trần cao (30 ảnh, 20 gợi ý, 20 câu hỏi Coach mỗi ngày) để chống lạm dụng. Người dùng bình thường gần như không chạm tới.'),
  ];

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: 24,
      depth: 5,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Column(
          children: [
            for (final (q, a) in _items)
              ExpansionTile(
                shape: const RoundedRectangleBorder(),
                collapsedShape: const RoundedRectangleBorder(),
                iconColor: ProColors.violet,
                collapsedIconColor: ProColors.muted,
                tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                title: Text(q,
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: ProColors.ink)),
                children: [
                  Text(a, style: GoogleFonts.inter(fontSize: 13, height: 1.5, color: ProColors.muted)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
