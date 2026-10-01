import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/billing.dart';
import '../../navigation/navigation_types.dart';
import '../../utils/responsive.dart';
import '../neu/neu.dart';
import 'pro_badge.dart';
import 'pro_features.dart';

/// Lý do mở paywall — quyết định icon + tiêu đề cho đúng ngữ cảnh.
enum PaywallReason {
  photoLimit(Icons.photo_camera_rounded, 'Hết lượt chụp AI hôm nay',
      'Lượt miễn phí làm mới lúc 0h. Lên Pro để chụp thoải mái cả bữa phụ và chụp lại khi cần.'),
  suggestionLimit(Icons.restaurant_menu_rounded, 'Hết lượt gợi ý món hôm nay',
      'Pro cho bạn tới 20 lần gợi ý mỗi ngày để chọn món hợp khẩu vị.'),
  coachLimit(Icons.forum_rounded, 'Hết lượt hỏi AI Coach hôm nay',
      'Pro cho bạn tới 20 câu hỏi mỗi ngày với AI Coach.'),
  history(Icons.history_rounded, 'Ngày này nằm ngoài 30 ngày gần nhất',
      'Gói Free xem được 30 ngày gần nhất. Lên Pro để xem lại toàn bộ hành trình ăn uống.'),
  coachHistory(Icons.chat_bubble_outline_rounded, 'Tin nhắn cũ hơn 7 ngày đã ẩn',
      'Lên Pro để xem lại toàn bộ lịch sử trò chuyện với AI Coach.'),
  general(Icons.auto_awesome_rounded, 'Mở khoá Snaf Pro',
      'Ăn uống khoa học dễ hơn với AI không giới hạn khắt khe.');

  final IconData icon;
  final String title;
  final String message;
  const PaywallReason(this.icon, this.title, this.message);

  static PaywallReason? fromErrorCode(String code) => switch (code) {
        'ai_daily_limit_exceeded' => photoLimit,
        'ai_suggestion_limit_exceeded' => suggestionLimit,
        'ai_coach_limit_exceeded' => coachLimit,
        'pro_required' => history,
        _ => null,
      };
}

/// Đang mở paywall — chặn mở chồng khi bấm nhanh hoặc 2 lỗi 429 đến liền nhau.
bool _paywallOpen = false;

/// Mở paywall: bottom sheet trên mobile, dialog giữa màn trên màn rộng.
Future<void> showPaywall(BuildContext context, PaywallReason reason) async {
  if (_paywallOpen) return;
  _paywallOpen = true;
  try {
    if (context.isWide) {
      await showDialog<void>(
        context: context,
        barrierColor: const Color(0x662B2440),
        builder: (_) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: _PaywallBody(reason: reason, dialog: true),
          ),
        ),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _PaywallBody(reason: reason, dialog: false),
      );
    }
  } finally {
    _paywallOpen = false;
  }
}

class _PaywallBody extends StatelessWidget {
  final PaywallReason reason;
  final bool dialog;

  const _PaywallBody({required this.reason, required this.dialog});

  void _openPlans(BuildContext context) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(AppRoutes.pro);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final radius = dialog
        ? BorderRadius.circular(28)
        : const BorderRadius.vertical(top: Radius.circular(28));

    return Container(
      decoration: BoxDecoration(
        color: NeuTones.mainWhite.base,
        borderRadius: radius,
        boxShadow: const [BoxShadow(color: Color(0x332B2440), blurRadius: 30, offset: Offset(0, 10))],
      ),
      padding: EdgeInsets.fromLTRB(24, dialog ? 28 : 12, 24, 20 + (dialog ? 0 : bottom)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!dialog)
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D3E6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ProIconTile(icon: reason.icon, size: 64),
                  const Positioned(right: -14, top: -8, child: ProBadge(fontSize: 10)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(reason.title,
                textAlign: TextAlign.center, style: NeuText.heading18.copyWith(fontSize: 20)),
            const SizedBox(height: 6),
            Text(
              reason.message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13.5, height: 1.5, color: ProColors.muted),
            ),
            const SizedBox(height: 20),
            NeuCard(
              radius: 20,
              depth: NeuDepth.s,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  for (final (icon, text) in proHighlights)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: ProColors.softBg,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(icon, size: 16, color: ProColors.violet),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(text,
                                style: GoogleFonts.inter(
                                    fontSize: 13.5, fontWeight: FontWeight.w500, color: ProColors.ink)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: 'Chỉ từ ', style: GoogleFonts.inter(color: ProColors.muted)),
                TextSpan(
                  text: '${formatVnd(BillingCycle.yearly.perMonth)}/tháng',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: ProColors.ink),
                ),
                TextSpan(text: ' · huỷ bất cứ lúc nào', style: GoogleFonts.inter(color: ProColors.muted)),
              ]),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            NeuButton(
              onPressed: () => _openPlans(context),
              tone: NeuTones.violet,
              height: 52,
              child: Text(
                'Xem các gói Pro',
                style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Để sau', style: GoogleFonts.inter(color: ProColors.muted)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
