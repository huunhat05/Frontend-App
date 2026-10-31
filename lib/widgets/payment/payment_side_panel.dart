import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/billing.dart';
import '../../screens/pro/pro_widgets.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import '../pro/pro_badge.dart' show ProColors;

class SidePanel extends StatelessWidget {
  final CheckoutSession session;
  final bool ended;
  final bool checking;
  final VoidCallback onCheck;
  final VoidCallback onCancel;
  final void Function(String label, String value, {bool digitsOnly, bool stripSpaces}) onCopy;

  const SidePanel({
    super.key,
    required this.session,
    required this.ended,
    required this.checking,
    required this.onCheck,
    required this.onCancel,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final qr = session.method.showsQr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (qr && !ended) ...[
          const ProSectionTitle('Thông tin chuyển khoản'),
          NeuCard(
            radius: 22,
            depth: 5,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                InfoRow(label: 'Ngân hàng', value: session.bankName ?? '—'),
                InfoRow(
                  label: 'Số tài khoản',
                  value: session.accountNumber ?? '—',
                  onCopy: session.accountNumber == null
                      ? null
                      : () => onCopy('số tài khoản', session.accountNumber!, digitsOnly: true),
                ),
                InfoRow(label: 'Chủ tài khoản', value: session.accountName ?? '—'),
                InfoRow(
                  label: 'Số tiền',
                  value: formatVnd(session.amount),
                  onCopy: () => onCopy('số tiền', session.amount.toString(), digitsOnly: true),
                ),
                InfoRow(
                  label: 'Nội dung',
                  value: session.transferNote ?? '—',
                  highlight: true,
                  onCopy: session.transferNote == null
                      ? null
                      : () => onCopy('nội dung chuyển khoản', session.transferNote!),
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const ProNote(
            icon: Icons.error_outline_rounded,
            text: 'Giữ nguyên nội dung chuyển khoản để được xác nhận tự động.',
          ),
          const SizedBox(height: 20),
          const ProSectionTitle('Cách thanh toán'),
          // Trên điện thoại không tự quét được màn hình của chính mình.
          const Steps(steps: [
            'Bấm "Tải mã QR về máy" (hoặc chụp màn hình), hoặc sao chép số tài khoản ở trên',
            'Mở app ngân hàng → Quét QR → chọn ảnh mã QR vừa lưu',
            'Kiểm tra số tiền, nội dung rồi xác nhận',
          ]),
        ],
        if (!ended) ...[
          const SizedBox(height: 20),
          NeuButton(
            onPressed: checking ? null : onCheck,
            loading: checking,
            tone: NeuTones.secondaryButton,
            height: 50,
            child: Text('Tôi đã thanh toán', style: NeuText.button16Ink),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onCancel,
            child: Text('Huỷ giao dịch', style: GoogleFonts.inter(color: ProColors.muted)),
          ),
        ],
      ],
    );
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onCopy;
  final bool highlight;
  final bool last;

  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.onCopy,
    this.highlight = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.proDivider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: highlight ? ProColors.violet : ProColors.ink,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Sao chép',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 17, color: ProColors.violet),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class Steps extends StatelessWidget {
  final List<String> steps;
  const Steps({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: ProColors.softBg, shape: BoxShape.circle),
                  child: Text('${i + 1}',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: ProColors.violet)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(steps[i],
                        style: GoogleFonts.inter(fontSize: 13.5, height: 1.4, color: ProColors.ink)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
