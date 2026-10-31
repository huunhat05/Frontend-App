import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'result_style.dart';

// ─── Đang phân tích ───────────────────────────────────────────────────────────

const _kAnalyzeSteps = [
  (0, 'Nhận diện món ăn trong ảnh'),
  (3500, 'Ước lượng khẩu phần'),
  (7500, 'Tính calo & chấm điểm bữa ăn'),
];

/// Các bước phân tích — ước theo thời gian (API không báo tiến độ thật), tính
/// từ lúc job bắt đầu nên mở lại màn giữa chừng vẫn đúng bước.
class AnalyzingCard extends StatefulWidget {
  final DateTime startedAt;
  final VoidCallback onLeave;

  const AnalyzingCard({super.key, required this.startedAt, required this.onLeave});

  @override
  State<AnalyzingCard> createState() => _AnalyzingCardState();
}

class _AnalyzingCardState extends State<AnalyzingCard> {
  Timer? _timer;
  int _current = 0;

  int _stepAt(Duration elapsed) {
    var c = 0;
    for (var i = 0; i < _kAnalyzeSteps.length; i++) {
      if (elapsed.inMilliseconds >= _kAnalyzeSteps[i].$1) c = i;
    }
    return c;
  }

  @override
  void initState() {
    super.initState();
    _current = _stepAt(DateTime.now().difference(widget.startedAt));
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final next = _stepAt(DateTime.now().difference(widget.startedAt));
      if (next != _current && mounted) setState(() => _current = next);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI đang phân tích món ăn…',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ResultStyle.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Thường mất 5–15 giây.',
                  style: GoogleFonts.inter(fontSize: 12.5, color: ResultStyle.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Column(
              children: [
                for (var i = 0; i < _kAnalyzeSteps.length; i++)
                  _buildStep(i, reduceMotion),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline_rounded,
                      size: 17, color: AppColors.gradientEnd),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bạn có thể rời màn này — AI vẫn chạy nền và báo khi xong.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      height: 1.45,
                      color: AppColors.plumText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          NeuButton(
            onPressed: widget.onLeave,
            tone: NeuTones.secondaryButton,
            height: 46,
            depth: NeuDepth.m,
            child: Text('Về trang chủ', style: NeuText.button16Ink),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(int i, bool reduceMotion) {
    final done = i < _current;
    final active = i == _current;
    return Opacity(
      opacity: done || active ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done
                    ? ResultStyle.greenGradient
                    : active
                        ? ResultStyle.purpleGradient
                        : null,
                color: done || active ? null : AppColors.stepTrack,
              ),
              alignment: Alignment.center,
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 16, color: Colors.white)
                  : active
                      ? (reduceMotion
                          ? const Icon(Icons.more_horiz_rounded,
                              size: 16, color: Colors.white)
                          : const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ))
                      : Text(
                          '${i + 1}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lavenderMuted,
                          ),
                        ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _kAnalyzeSteps[i].$2,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: ResultStyle.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

