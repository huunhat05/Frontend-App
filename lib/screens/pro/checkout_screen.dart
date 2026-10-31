import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/billing.dart';
import '../../data/pending_checkout_store.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/pro/pro_badge.dart';
import 'pro_widgets.dart';

/// Bước 2/3: xác nhận gói + chọn phương thức thanh toán.
///
/// Phương thức thanh toán (xem [PaymentMethod.available]): hiện chỉ chuyển
/// khoản VietQR — giống nhau trên mọi nền tảng.
class CheckoutScreen extends ConsumerStatefulWidget {
  final BillingCycle initialCycle;

  const CheckoutScreen({super.key, required this.initialCycle});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  late BillingCycle _cycle = widget.initialCycle;
  late final List<PaymentMethod> _methods = PaymentMethod.available();
  late PaymentMethod _method = _methods.first;
  bool _submitting = false;

  Future<void> _pay() async {
    if (_submitting) return;
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    setState(() => _submitting = true);
    try {
      final repo = ref.read(subscriptionRepositoryProvider);
      final shown = _price.amount;
      final session = await repo.createCheckout(_cycle, _method);
      if (!mounted || !storage.isCurrentSession(generation)) return;
      final account = await storage.readAccountId();
      if (!mounted || !storage.isCurrentSession(generation)) return;
      if (account != null) {
        await PendingCheckoutStore.save(session, accountId: account,
          isCurrentSession: () => storage.isCurrentSession(generation));
      }
      if (!mounted || !storage.isCurrentSession(generation)) return;
      // Giá chốt ở server lúc tạo đơn — admin vừa bật/tắt ưu đãi thì báo cho user.
      if (session.amount != shown) {
        AppToast.info(
          context,
          session.amount > shown
              ? AppMessages.promoEnded(formatVnd(session.amount))
              : AppMessages.priceUpdated(formatVnd(session.amount)),
        );
      }
      ref.invalidate(planPricingProvider);
      context.push(AppRoutes.proPayment, extra: session);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'billing_unavailable') {
        AppToast.info(context, e.message, icon: Icons.schedule_rounded);
      } else {
        AppToast.error(context, e.friendlyMessage);
      }
    } catch (_) {
      if (mounted) AppToast.error(context, AppMessages.createTransactionFailed);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  PlanPrice get _price =>
      (ref.read(planPricingProvider).valueOrNull ?? PlanPricing.fallback)[_cycle];

  @override
  Widget build(BuildContext context) {
    final pricing = ref.watch(planPricingProvider).valueOrNull ?? PlanPricing.fallback;
    final price = pricing[_cycle];
    final payLabel = 'Thanh toán ${formatVnd(price.amount)}';

    final summary = _OrderSummary(
      price: price,
      onChangeCycle: (c) => setState(() => _cycle = c),
    );
    final methods = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProSectionTitle('Phương thức thanh toán'),
        for (var i = 0; i < _methods.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _MethodTile(
            method: _methods[i],
            recommended: i == 0 && _methods.length > 1,
            single: _methods.length == 1,
            selected: _methods[i] == _method,
            onTap: () => setState(() => _method = _methods[i]),
          ),
        ],
        const SizedBox(height: 16),
        const ProNote(
          icon: Icons.event_available_rounded,
          text: 'Thanh toán 1 lần, KHÔNG tự gia hạn. Gần hết hạn Snaf sẽ nhắc bạn.',
        ),
        const SizedBox(height: 8),
        const ProNote(
          icon: Icons.verified_user_outlined,
          text: 'Thanh toán được xác nhận tự động qua chuyển khoản ngân hàng. Snaf không lưu thông tin thẻ/tài khoản của bạn.',
        ),
      ],
    );
    final terms = Text(
      'Bằng việc thanh toán, bạn đồng ý với Điều khoản sử dụng và Chính sách hoàn tiền của Snaf.',
      style: GoogleFonts.inter(fontSize: 11.5, height: 1.45, color: ProColors.muted),
    );
    final payButton = NeuButton(
      onPressed: _pay,
      loading: _submitting,
      tone: NeuTones.violet,
      height: 54,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, size: 18, color: NeuTones.violet.onColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(payLabel,
                overflow: TextOverflow.ellipsis,
                style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
          ),
        ],
      ),
    );

    return ProScaffold(
      title: 'Thanh toán',
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CheckoutSteps(current: 1),
            const SizedBox(height: 20),
            summary,
            const SizedBox(height: 24),
            methods,
            const SizedBox(height: 12),
            terms,
          ],
        ),
      ),
      bottomBar: ProBottomBar(caption: 'Tổng thanh toán', amount: formatVnd(price.amount), button: payButton),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  final PlanPrice price;
  final ValueChanged<BillingCycle> onChangeCycle;

  const _OrderSummary({required this.price, required this.onChangeCycle});

  @override
  Widget build(BuildContext context) {
    final label = GoogleFonts.inter(fontSize: 13, color: ProColors.muted);
    final value = GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: ProColors.ink);
    final cycle = price.cycle;
    final yearly = cycle == BillingCycle.yearly;
    final fullPrice = BillingCycle.monthly.price * cycle.months;
    final promoOff = price.originalAmount - price.amount;

    return NeuCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ProIconTile(size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Snaf Pro',
                        style: GoogleFonts.baloo2(fontSize: 18, fontWeight: FontWeight.w700, color: ProColors.ink)),
                    Text(yearly ? '12 tháng · ${formatVnd(price.perMonth)}/tháng' : '1 tháng',
                        style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Đổi gói ngay tại đây, không phải quay lại bước 1.
          NeuSegmented<BillingCycle>(
            options: const [(BillingCycle.monthly, 'Tháng'), (BillingCycle.yearly, 'Năm')],
            value: cycle,
            onChanged: onChangeCycle,
            height: 40,
            main: true,
            thumbTone: NeuTones.violet,
            selectedStyle: GoogleFonts.baloo2(
                fontSize: 14, fontWeight: FontWeight.w700, color: NeuTones.violet.onColor),
            unselectedStyle: GoogleFonts.baloo2(
                fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textHint),
          ),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: Text('Giá gói', style: label)), Text(formatVnd(fullPrice), style: value)]),
          if (yearly) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text('Ưu đãi gói năm', style: label)),
              Text('-${formatVnd(fullPrice - cycle.price)}',
                  style: value.copyWith(color: AppColors.successInk)),
            ]),
          ],
          if (promoOff > 0) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text('Ưu đãi lần nạp đầu (-${price.discountPercent}%)', style: label)),
              Text('-${formatVnd(promoOff)}', style: value.copyWith(color: AppColors.successInk)),
            ]),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.softDivider),
          ),
          Row(
            children: [
              Expanded(child: Text('Tổng cộng', style: value.copyWith(fontSize: 14))),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  formatVnd(price.amount),
                  key: ValueKey((cycle, price.amount)),
                  style: GoogleFonts.baloo2(fontSize: 24, fontWeight: FontWeight.w800, color: ProColors.ink),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final PaymentMethod method;
  final bool recommended;
  final bool selected;
  final bool single;
  final VoidCallback onTap;

  const _MethodTile({
    required this.method,
    required this.recommended,
    this.single = false,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: method.title,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? ProColors.softBg : AppColors.cardBgSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? ProColors.violet : AppColors.optionBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              PaymentMethodLogo(method: method),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(method.title,
                            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w700, color: ProColors.ink)),
                        if (recommended)
                          Text('Khuyên dùng',
                              style: GoogleFonts.inter(
                                  fontSize: 11, fontWeight: FontWeight.w700, color: ProColors.violet)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(method.subtitle,
                        style: GoogleFonts.inter(fontSize: 12, height: 1.35, color: ProColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Chỉ có một phương thức: hiện dấu tick thay vì radio.
              Icon(
                single
                    ? Icons.check_circle_rounded
                    : selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                color: selected ? ProColors.violet : AppColors.radioOff,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ô logo phương thức — màu nhận diện, chữ tự vẽ (không nhúng logo bản quyền).
class PaymentMethodLogo extends StatelessWidget {
  final PaymentMethod method;
  final double size;

  const PaymentMethodLogo({super.key, required this.method, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Widget child) = switch (method) {
      PaymentMethod.bankQr => (AppColors.bankQrTint, Icon(Icons.qr_code_2_rounded, color: ProColors.violet, size: size * .55)),
      PaymentMethod.momo => (AppColors.brandMomo, _word('MoMo')),
      PaymentMethod.vnpay => (AppColors.brandVnpay, _word('VNPAY')),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .3)),
      child: child,
    );
  }

  Widget _word(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FittedBox(
          child: Text(text,
              style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 13)),
        ),
      );
}
