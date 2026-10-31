import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/billing.dart';
import '../../theme/app_colors.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/pro/pro_badge.dart';
import '../../widgets/pro/pro_features.dart';

/// Khung chung cho các màn Pro: nền neu, AppBar trong suốt, nội dung giới hạn
/// bề rộng, thanh CTA dính đáy trên mobile.
class ProScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? bottomBar;
  final bool showBack;
  final VoidCallback? onBack;

  const ProScaffold({
    super.key,
    required this.title,
    required this.body,
    this.bottomBar,
    this.showBack = true,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeuTones.mainWhite.base,
      appBar: AppBar(
        backgroundColor: NeuTones.mainWhite.base,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: showBack
            ? IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back_rounded, color: ProColors.ink),
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              )
            : null,
        titleSpacing: showBack ? 0 : 20,
        title: Text(title, style: NeuText.heading18),
      ),
      body: SafeArea(top: false, bottom: bottomBar == null, child: body),
      bottomNavigationBar: bottomBar,
    );
  }
}

/// Thanh CTA dính đáy (mobile): tổng tiền bên trái, nút bên phải.
class ProBottomBar extends StatelessWidget {
  final String caption;
  final String amount;
  final Widget button;

  const ProBottomBar({super.key, required this.caption, required this.amount, required this.button});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: NeuTones.mainWhite.base,
        boxShadow: const [BoxShadow(color: AppColors.lavenderShadowA12, blurRadius: 20, offset: Offset(0, -6))],
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(caption, style: GoogleFonts.inter(fontSize: 12, color: ProColors.muted)),
              Text(amount,
                  style: GoogleFonts.baloo2(fontSize: 22, fontWeight: FontWeight.w800, color: ProColors.ink, height: 1.1)),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(child: button),
        ],
      ),
    );
  }
}

/// Màu nhấn ưu đãi (pink-700) — chữ trắng đạt tương phản 4.5:1.
const kPromoPink = AppColors.pink700;

/// Thẻ chọn gói tháng/năm (dạng radio).
class PlanOptionCard extends StatelessWidget {
  final PlanPrice price;
  final bool selected;
  final VoidCallback onTap;

  const PlanOptionCard({super.key, required this.price, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cycle = price.cycle;
    final yearly = cycle == BillingCycle.yearly;
    final discounted = price.isDiscounted;
    return Semantics(
      button: true,
      selected: selected,
      label: discounted
          ? '${cycle.label} ${formatVnd(price.amount)}, giảm ${price.discountPercent}% từ ${formatVnd(price.originalAmount)}'
          : '${cycle.label} ${formatVnd(price.amount)}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: selected ? ProColors.softBg : AppColors.cardBgSoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? ProColors.violet : AppColors.optionBorder,
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? const [BoxShadow(color: AppColors.secondaryA15, blurRadius: 18, offset: Offset(0, 6))]
                : const [],
          ),
          child: Row(
            children: [
              _Radio(selected: selected),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(cycle.label,
                            style: GoogleFonts.baloo2(fontSize: 17, fontWeight: FontWeight.w700, color: ProColors.ink)),
                        if (yearly)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.mintBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('Tiết kiệm ${cycle.savePercent}%',
                                style: GoogleFonts.inter(
                                    fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.successInk)),
                          ),
                        if (discounted)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: kPromoPink,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('-${price.discountPercent}% lần đầu',
                                style: GoogleFonts.inter(
                                    fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      yearly
                          ? 'Chỉ ${formatVnd(price.perMonth)}/tháng, trả 1 lần/năm'
                          : discounted
                              ? 'Ưu đãi cho lần nạp đầu tiên'
                              : 'Linh hoạt, gia hạn từng tháng',
                      style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (discounted)
                    Text(formatVnd(price.originalAmount),
                        style: GoogleFonts.inter(
                            fontSize: 12,
                            color: ProColors.muted,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: ProColors.muted)),
                  Text(formatVnd(price.amount),
                      style: GoogleFonts.baloo2(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: discounted ? ProColors.violet : ProColors.ink)),
                  Text(cycle.periodLabel, style: GoogleFonts.inter(fontSize: 11, color: ProColors.muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? ProColors.violet : Colors.white,
        border: Border.all(color: selected ? ProColors.violet : AppColors.radioOff, width: 2),
      ),
      child: selected ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
    );
  }
}

/// Bảng so sánh Free / Pro.
class ProComparisonTable extends StatelessWidget {
  final List<ProFeatureRow> rows;

  const ProComparisonTable({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final head = GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: ProColors.muted);
    return NeuCard(
      radius: 24,
      depth: 5,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(flex: 10, child: Text('Tính năng', style: head)),
              Expanded(flex: 6, child: Text('Free', style: head, textAlign: TextAlign.center)),
              const Expanded(flex: 6, child: Center(child: ProBadge(fontSize: 10))),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.proDivider),
            _ComparisonRow(row: rows[i]),
          ],
        ],
      ),
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  final ProFeatureRow row;
  const _ComparisonRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final cell = GoogleFonts.inter(fontSize: 12.5, color: ProColors.ink, height: 1.3);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            flex: 10,
            child: Row(
              children: [
                Icon(row.icon, size: 18, color: ProColors.violet),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: row.title, style: cell.copyWith(fontWeight: FontWeight.w600)),
                      if (row.soon)
                        TextSpan(
                          text: '  Sắp có',
                          style: GoogleFonts.inter(
                              fontSize: 10.5, fontWeight: FontWeight.w700, color: ProColors.amber),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: row.freeLocked
                ? const Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.lavenderIcon)
                : Text(row.free, style: cell.copyWith(color: ProColors.muted), textAlign: TextAlign.center),
          ),
          Expanded(
            flex: 6,
            child: row.pro == 'Có'
                ? const Icon(Icons.check_circle_rounded, size: 18, color: ProColors.violet)
                : Text(row.pro,
                    style: cell.copyWith(fontWeight: FontWeight.w700, color: ProColors.violet),
                    textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// Thanh tiến trình 3 bước: Chọn gói → Thanh toán → Hoàn tất.
class CheckoutSteps extends StatelessWidget {
  final int current; // 0..2

  const CheckoutSteps({super.key, required this.current});

  static const _labels = ['Chọn gói', 'Thanh toán', 'Hoàn tất'];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _labels.length; i++) ...[
          if (i > 0)
            Expanded(
              flex: 2,
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: i <= current ? ProColors.violet : AppColors.stepperOff,
              ),
            ),
          Flexible(
            flex: 5,
            child: _Step(index: i, label: _labels[i], state: i < current ? 2 : (i == current ? 1 : 0)),
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int index;
  final String label;
  final int state; // 0 chưa, 1 đang, 2 xong

  const _Step({required this.index, required this.label, required this.state});

  @override
  Widget build(BuildContext context) {
    final active = state > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? ProColors.violet : AppColors.softDivider,
          ),
          child: state == 2
              ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
              : Text('${index + 1}',
                  style: GoogleFonts.inter(
                      fontSize: 11, fontWeight: FontWeight.w700, color: active ? Colors.white : ProColors.muted)),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: state == 1 ? FontWeight.w700 : FontWeight.w500,
                  color: active ? ProColors.ink : ProColors.muted)),
        ),
      ],
    );
  }
}

/// Dòng ghi chú nhỏ có icon (bảo mật, gia hạn...).
class ProNote extends StatelessWidget {
  final IconData icon;
  final String text;

  const ProNote({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: ProColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: GoogleFonts.inter(fontSize: 12, height: 1.45, color: ProColors.muted)),
        ),
      ],
    );
  }
}

/// Tiêu đề mục nhỏ.
class ProSectionTitle extends StatelessWidget {
  final String text;
  const ProSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: GoogleFonts.baloo2(fontSize: 17, fontWeight: FontWeight.w700, color: ProColors.ink)),
      );
}
