import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/billing.dart';
import '../../data/models/entitlements.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../widgets/pro/pro_features.dart';
import '../../widgets/pro/quota_meter.dart';
import 'pro_widgets.dart';

/// Trang giới thiệu & chọn gói Pro (bước 1/3).
///
/// - Web PC (>= 880px): 2 cột — giới thiệu + bảng so sánh bên trái, thẻ chọn
///   gói dính bên phải.
/// - Webapp mobile / app: 1 cột, thanh CTA dính đáy.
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

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= kProWideBreakpoint;
      final ctaLabel = e?.isPro == true ? 'Gia hạn Pro' : 'Tiếp tục';

      final plans = _PlanPicker(
        cycle: _cycle,
        onChanged: (c) => setState(() => _cycle = c),
      );

      final intro = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Hero(wide: wide),
          if (e != null && e.isPro) ...[
            const SizedBox(height: 20),
            _CurrentProCard(e: e),
          ],
          if (!wide) ...[
            const SizedBox(height: 24),
            const ProSectionTitle('Chọn gói'),
            plans,
          ],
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
      );

      if (wide) {
        return ProScaffold(
          title: 'Snaf Pro',
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 12, 32, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: intro),
                    const SizedBox(width: 32),
                    // Cột phải: thẻ chọn gói + CTA (PC không cần thanh đáy).
                    SizedBox(
                      width: 410,
                      child: NeuCard(
                        radius: 28,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const CheckoutSteps(current: 0),
                            const SizedBox(height: 20),
                            const ProSectionTitle('Chọn gói'),
                            plans,
                            const SizedBox(height: 18),
                            _TotalLine(cycle: _cycle),
                            const SizedBox(height: 14),
                            NeuButton(
                              onPressed: _continue,
                              tone: NeuTones.violet,
                              height: 54,
                              child: Text('$ctaLabel · ${formatVnd(_cycle.price)}',
                                  style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
                            ),
                            const SizedBox(height: 10),
                            const ProNote(
                                icon: Icons.lock_outline_rounded,
                                text: 'Thanh toán qua cổng được cấp phép, Snaf không lưu thông tin thẻ.'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return ProScaffold(
        title: 'Snaf Pro',
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: intro,
        ),
        bottomBar: ProBottomBar(
          caption: _cycle.label,
          amount: formatVnd(_cycle.price),
          button: NeuButton(
            onPressed: _continue,
            tone: NeuTones.violet,
            height: 52,
            child: Text(ctaLabel, style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
          ),
        ),
      );
    });
  }
}

class _Hero extends StatelessWidget {
  final bool wide;
  const _Hero({required this.wide});

  @override
  Widget build(BuildContext context) {
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final textAlign = wide ? TextAlign.start : TextAlign.center;
    return Column(
      crossAxisAlignment: align,
      children: [
        const SizedBox(height: 8),
        ProIconTile(size: wide ? 72 : 64),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Ăn uống khoa học\n', style: NeuText.heading26.copyWith(fontSize: wide ? 34 : 28)),
            TextSpan(
              text: 'cùng AI không giới hạn',
              style: NeuText.heading26.copyWith(
                fontSize: wide ? 34 : 28,
                foreground: Paint()
                  ..shader = ProColors.gradient.createShader(const Rect.fromLTWH(0, 0, 360, 40)),
              ),
            ),
          ]),
          textAlign: textAlign,
        ),
        const SizedBox(height: 10),
        Text(
          'Chụp mọi bữa ăn, hỏi AI Coach thoải mái và xem lại toàn bộ hành trình của bạn.',
          textAlign: textAlign,
          style: GoogleFonts.inter(fontSize: 14.5, height: 1.55, color: ProColors.muted),
        ),
      ],
    );
  }
}

class _PlanPicker extends StatelessWidget {
  final BillingCycle cycle;
  final ValueChanged<BillingCycle> onChanged;

  const _PlanPicker({required this.cycle, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in const [BillingCycle.yearly, BillingCycle.monthly]) ...[
          PlanOptionCard(cycle: c, selected: c == cycle, onTap: () => onChanged(c)),
          if (c == BillingCycle.yearly) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _TotalLine extends StatelessWidget {
  final BillingCycle cycle;
  const _TotalLine({required this.cycle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text('Tổng thanh toán', style: GoogleFonts.inter(fontSize: 13, color: ProColors.muted)),
        ),
        Text(formatVnd(cycle.price),
            style: GoogleFonts.baloo2(fontSize: 22, fontWeight: FontWeight.w800, color: ProColors.ink)),
      ],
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
        gradient: const LinearGradient(colors: [Color(0xFFF3ECFF), Color(0xFFFFF4E6)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4D6FA)),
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
