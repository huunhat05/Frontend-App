import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/models/billing.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import '../pro/pro_badge.dart' show ProColors;

/// Chế độ demo: tài khoản/QR là giả, không được chuyển tiền thật.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.paymentErrorBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.paymentErrorBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.paymentErrorBorder, borderRadius: BorderRadius.circular(8)),
              child: Text('DEMO',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Mã giả lập — KHÔNG chuyển tiền thật. Đơn sẽ tự xác nhận sau vài giây.',
                  style: GoogleFonts.inter(fontSize: 12, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.paymentErrorText)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mã QR thật: ưu tiên chuỗi VietQR [CheckoutSession.qrPayload]; không có thì
/// ảnh [CheckoutSession.qrImageUrl]; không có cả hai thì báo lỗi (không bao giờ
/// vẽ QR giả từ id đơn).
class QrView extends StatelessWidget {
  final CheckoutSession session;
  final double size;
  final VoidCallback onRetry;

  const QrView({super.key, required this.session, required this.size, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final payload = session.qrPayload;
    final url = session.qrImageUrl;
    if (payload != null && payload.trim().isNotEmpty) {
      return QrImageView(
        data: payload,
        size: size,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ProColors.ink),
        dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square, color: ProColors.ink),
        errorStateBuilder: (_, __) => _error(),
      );
    }
    if (url != null && url.trim().isNotEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          errorBuilder: (_, __, ___) => _error(),
        ),
      );
    }
    return _error();
  }

  Widget _error() => SizedBox(
        width: size,
        height: size,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.qr_code_2_rounded, size: 40, color: ProColors.muted),
            const SizedBox(height: 10),
            Text('Không tải được mã QR',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: ProColors.ink)),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onRetry,
              child: Text('Tạo mã mới', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: ProColors.violet)),
            ),
          ],
        ),
      );
}

/// Nhãn ưu đãi dưới số tiền: giá gốc gạch ngang + % giảm + số tiền tiết kiệm.
class DiscountPill extends StatelessWidget {
  final CheckoutSession session;
  const DiscountPill({super.key, required this.session});

  static const _fg = AppColors.paymentSuccessText;

  @override
  Widget build(BuildContext context) {
    final s = session;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: AppColors.mintBg, borderRadius: BorderRadius.circular(12)),
      child: Text.rich(
        TextSpan(children: [
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.local_offer_rounded, size: 16, color: _fg),
            ),
          ),
          TextSpan(
            text: 'Đã giảm ${s.discountPercent}% lần nạp đầu',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const TextSpan(text: ' · '),
          TextSpan(
            text: formatVnd(s.originalAmount),
            style: const TextStyle(decoration: TextDecoration.lineThrough, decorationColor: _fg),
          ),
          TextSpan(text: ' · tiết kiệm ${formatVnd(s.originalAmount - s.amount)}'),
        ]),
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(fontSize: 13, color: _fg, height: 1.4),
      ),
    );
  }
}

class WaitingPill extends StatefulWidget {
  final String text;
  const WaitingPill({super.key, required this.text});

  @override
  State<WaitingPill> createState() => _WaitingPillState();
}

class _WaitingPillState extends State<WaitingPill> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: AppColors.paymentWarningBg, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: Tween(begin: .3, end: 1.0).animate(_c),
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: ProColors.amber, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 8),
            Text(widget.text,
                style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warningInk,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        ),
      ),
    );
  }
}

class EndedCard extends StatelessWidget {
  final CheckoutStatus status;
  final VoidCallback onRetry;
  const EndedCard({super.key, required this.status, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final expired = status == CheckoutStatus.expired;
    return NeuCard(
      radius: 28,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          NeuSurface(
            tone: NeuTones.warningSoft,
            radius: 20,
            depth: NeuDepth.m,
            flat: true,
            width: 64,
            height: 64,
            child: Icon(expired ? Icons.timer_off_rounded : Icons.cancel_outlined,
                size: 30, color: AppColors.warningInk),
          ),
          const SizedBox(height: 16),
          Text(expired ? 'Mã thanh toán đã hết hạn' : 'Giao dịch đã bị huỷ',
              style: GoogleFonts.baloo2(fontSize: 20, fontWeight: FontWeight.w700, color: ProColors.ink)),
          const SizedBox(height: 6),
          Text(
            'Nếu bạn đã chuyển khoản, Pro vẫn sẽ được kích hoạt khi hệ thống nhận được tiền. Nếu chưa, hãy tạo mã mới.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, height: 1.5, color: ProColors.muted),
          ),
          const SizedBox(height: 20),
          NeuButton(
            onPressed: onRetry,
            tone: NeuTones.violet,
            height: 50,
            child: Text('Tạo mã mới', style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
          ),
        ],
      ),
    );
  }
}
