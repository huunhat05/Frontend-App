import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/coach_message.dart';
import '../../theme/app_colors.dart';
import 'coach_header.dart';
import 'coach_style.dart';

class CoachDateSeparator extends StatelessWidget {
  final DateTime date;
  const CoachDateSeparator({super.key, required this.date});

  String _label() {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Hôm nay';
    if (DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Hôm qua';
    }
    return DateFormat('dd/MM/yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.coachBubbleBorder,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _label(),
            style: GoogleFonts.inter(
                fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.plumMuted),
          ),
        ),
      ),
    );
  }
}

/// Nội dung trả lời của AI: văn bản thuần, dòng bắt đầu bằng "- " / "• " /
/// "* " được vẽ thành gạch đầu dòng (backend dặn Gemini không dùng markdown
/// phức tạp, chỉ gạch đầu dòng + xuống dòng).
class _RichReply extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _RichReply({required this.text, required this.style});

  static final _bullet = RegExp(r'^\s*[-•*]\s+');

  @override
  Widget build(BuildContext context) {
    final lines = text.trim().split('\n');
    final children = <Widget>[];
    var gap = false;
    for (final raw in lines) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        gap = true;
        continue;
      }
      if (children.isNotEmpty) {
        children.add(SizedBox(height: gap ? 10 : 4));
      }
      gap = false;
      final m = _bullet.firstMatch(line);
      if (m != null) {
        children.add(Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: (style.fontSize ?? 15) * .55, right: 10, left: 2),
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(color: AppColors.violetBright, shape: BoxShape.circle),
              ),
            ),
            Expanded(child: Text(line.substring(m.end), style: style)),
          ],
        ));
      } else {
        children.add(Text(line, style: style));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

class CoachMessageBubble extends StatelessWidget {
  final CoachMessage message;
  final VoidCallback? onRetry;
  final VoidCallback onCopy;
  const CoachMessageBubble({super.key, required this.message, required this.onCopy, this.onRetry});

  static final _body = GoogleFonts.inter(fontSize: 15, color: CoachStyle.ink, height: 1.5);
  static final _meta = GoogleFonts.inter(fontSize: 12, color: CoachStyle.muted);

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == CoachRole.user;
    final maxW = MediaQuery.sizeOf(context).width * (isUser ? .78 : .82);
    return isUser ? _user(maxW) : _assistant(maxW);
  }

  Widget _user(double maxW) {
    final failed = message.failed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: maxW),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              gradient: failed ? null : CoachStyle.violetGradient,
              color: failed ? AppColors.coachErrorBg : null,
              border: failed ? Border.all(color: AppColors.coachErrorBorder) : null,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
              boxShadow: failed
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.violet.withValues(alpha: .22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Text(
              message.content,
              style: _body.copyWith(color: failed ? CoachStyle.ink : Colors.white),
            ),
          ),
          const SizedBox(height: 4),
          if (failed)
            TextButton.icon(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: CoachStyle.error,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text('Gửi lỗi · Thử lại',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                message.pending ? 'Đang gửi...' : DateFormat('HH:mm').format(message.createdAt),
                style: _meta,
              ),
            ),
        ],
      ),
    );
  }

  Widget _assistant(double maxW) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CoachAvatar(size: 30),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onLongPress: onCopy,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: maxW - 38),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: CoachStyle.line),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(20),
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.shadowPlumA06,
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _RichReply(text: message.content, style: _body),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        'AI Coach · ${DateFormat('HH:mm').format(message.createdAt)}',
                        style: _meta,
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      onPressed: onCopy,
                      tooltip: 'Sao chép',
                      icon: const Icon(Icons.content_copy_rounded, size: 15),
                      color: AppColors.coachHint,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CoachTypingIndicator extends StatelessWidget {
  const CoachTypingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        label: 'AI Coach đang soạn câu trả lời',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CoachAvatar(size: 30),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: CoachStyle.line),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 30, height: 10, child: _TypingDots()),
                  const SizedBox(width: 10),
                  Text('Đang soạn câu trả lời',
                      style: GoogleFonts.inter(fontSize: 13, color: CoachStyle.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(3, (i) {
            final t = (_ctrl.value + i * 0.2) % 1.0;
            final scale = 0.5 + 0.5 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
            return Opacity(
              opacity: 0.4 + 0.6 * scale,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.violetBright),
              ),
            );
          }),
        );
      },
    );
  }
}
