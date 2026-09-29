import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/food_analysis.dart';
import '../neu/neu.dart';
import '../../utils/responsive.dart';

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

Color _gradeColor(MealGrade grade) {
  switch (grade) {
    case MealGrade.a:
      return const Color(0xFF16A34A);
    case MealGrade.b:
      return const Color(0xFF0D9488);
    case MealGrade.c:
      return const Color(0xFFCA8A04);
    case MealGrade.d:
      return const Color(0xFFEA580C);
    case MealGrade.f:
      return const Color(0xFFDC2626);
  }
}

/// Thẻ chấm điểm bữa ăn — hiển thị trên màn kết quả phân tích AI. `score ==
/// null` (chưa có / hồ sơ chưa đủ targets) → không render gì (caller nên bọc
/// bằng `if (score != null || loading)`).
class MealScoreCard extends StatelessWidget {
  final MealScore? score;
  final String? comment;

  /// true khi đang chấm lại (debounce đang chạy) — giữ điểm cũ, hiện chỉ báo
  /// nhẹ thay vì xoá card.
  final bool loading;

  const MealScoreCard({super.key, required this.score, this.comment, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final score = this.score;
    if (score == null) return const SizedBox.shrink();
    final color = _gradeColor(score.grade);

    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _GradeBadge(grade: score.grade, value: score.value, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Điểm bữa ăn',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _kInk,
                          ),
                        ),
                        if (loading) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 11,
                            height: 11,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: Color(0xFFA78BFA),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (comment != null && comment!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _SpeechBubble(text: comment!.trim()),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...score.breakdown.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BreakdownBar(
                item: b,
                color: color,
                showAiIcon: b.key == 'QUALITY' && score.qualitySource == 'AI',
              ),
            ),
          ),
          if (score.highlights.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...score.highlights.map((h) => _NoteLine(icon: '✓', text: h, color: const Color(0xFF16A34A))),
          ],
          if (score.improvements.isNotEmpty) ...[
            SizedBox(height: score.highlights.isEmpty ? 6 : 2),
            ...score.improvements.map((h) => _NoteLine(icon: '↑', text: h, color: const Color(0xFFCA8A04))),
          ],
        ],
      ),
    );
  }
}

class _GradeBadge extends StatefulWidget {
  final MealGrade grade;
  final int value;
  final Color color;

  const _GradeBadge({required this.grade, required this.value, required this.color});

  @override
  State<_GradeBadge> createState() => _GradeBadgeState();
}

class _GradeBadgeState extends State<_GradeBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  )..forward();
  late final Animation<double> _scale = CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: 0.14),
          border: Border.all(color: widget.color, width: 2.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.grade.apiValue,
              style: GoogleFonts.baloo2(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: widget.color,
                height: 1,
              ),
            ),
            Text(
              '${widget.value}/100',
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeechBubble extends StatelessWidget {
  final String text;
  const _SpeechBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontStyle: FontStyle.italic,
          color: _kInk,
        ),
      ),
    );
  }
}

class _BreakdownBar extends StatelessWidget {
  final MealScoreBreakdownItem item;
  final Color color;

  /// true khi đây là thanh QUALITY và điểm đến từ AI (qualitySource == "AI")
  /// — hiện icon ✨ nhỏ cạnh nhãn (label chính vẫn lấy nguyên từ backend, vd
  /// "Chất lượng (AI)" — không hardcode ở client).
  final bool showAiIcon;

  const _BreakdownBar({required this.item, required this.color, this.showAiIcon = false});

  @override
  Widget build(BuildContext context) {
    final ratio = item.max > 0 ? (item.points / item.max).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      item.label,
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: _kInk),
                    ),
                  ),
                  if (showAiIcon) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.auto_awesome, size: 12, color: color),
                  ],
                ],
              ),
            ),
            Text(
              '${item.points}/${item.max}',
              style: GoogleFonts.inter(fontSize: 11, color: _kMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 7,
              backgroundColor: const Color(0xFFE5E1F0),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteLine extends StatelessWidget {
  final String icon;
  final String text;
  final Color color;

  const _NoteLine({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(fontSize: 12, color: _kInk),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon Material đại diện cho mỗi flag — dùng cho chip trong
/// [MealFlagsRow].
IconData _flagIcon(MealFlag flag) {
  switch (flag) {
    case MealFlag.vegetables:
      return Icons.eco_rounded;
    case MealFlag.leanProtein:
      return Icons.fitness_center_rounded;
    case MealFlag.wholeGrain:
      return Icons.grain_rounded;
    case MealFlag.fruit:
      return Icons.apple_rounded;
    case MealFlag.fried:
      return Icons.local_fire_department_rounded;
    case MealFlag.highSugar:
      return Icons.icecream_rounded;
    case MealFlag.sugaryDrink:
      return Icons.local_cafe_rounded;
    case MealFlag.processedMeat:
      return Icons.lunch_dining_rounded;
    case MealFlag.highSodium:
      return Icons.water_drop_rounded;
  }
}

/// Hàng chip nhỏ hiển thị các [MealFlag] của bữa ăn — rỗng thì không render.
class MealFlagsRow extends StatelessWidget {
  final List<MealFlag> flags;
  const MealFlagsRow({super.key, required this.flags});

  @override
  Widget build(BuildContext context) {
    if (flags.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: flags.map((f) {
        final color = f.isPositive ? const Color(0xFF16A34A) : const Color(0xFFB45309);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_flagIcon(f), size: 13, color: color),
              const SizedBox(width: 4),
              Text(
                f.label,
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Badge điểm gọn cho timeline (vd "B · 78") — chạm mở [showMealScoreSheet].
class MealScoreBadge extends StatelessWidget {
  final MealScore score;
  final VoidCallback? onTap;

  const MealScoreBadge({super.key, required this.score, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = _gradeColor(score.grade);
    return Semantics(
      button: onTap != null,
      label: 'Điểm bữa ăn ${score.value}, hạng ${score.grade.apiValue}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score.grade.apiValue,
                style: GoogleFonts.baloo2(
                  fontSize: 14,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${score.value}/100',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet chi tiết điểm của 1 bữa đã lưu (tái dùng [MealScoreCard]).
Future<void> showMealScoreSheet(
  BuildContext context, {
  required String title,
  required MealScore score,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: sheetConstraints(context),
    useRootNavigator: true, // phủ lên cả thanh điều hướng của MainShell
    backgroundColor: NeuTones.mainWhite.base,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: GoogleFonts.baloo2(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _kInk,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Chấm theo mục tiêu dinh dưỡng hiện tại của bạn',
                style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
              ),
              const SizedBox(height: 14),
              MealScoreCard(score: score),
            ],
          ),
        ),
      ),
    ),
  );
}
