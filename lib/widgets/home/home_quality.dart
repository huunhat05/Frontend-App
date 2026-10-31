import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_logic.dart';
import 'home_style.dart';

// Thẻ "Chất lượng hôm nay": gộp điểm chấm (MealScore) của các bữa đã ghi thành
// một điểm cả ngày. Hạng luôn đi kèm chữ (A · Rất cân đối), không chỉ màu.

// Bản đậm của màu hạng — đủ tương phản 4.5:1 khi làm chữ trên nền trắng.
const _gradeColor = {
  DayGrade.a: AppColors.green700,
  DayGrade.b: AppColors.teal700,
  DayGrade.c: AppColors.yellow700,
  DayGrade.d: AppColors.orange700,
  DayGrade.f: AppColors.errorInk,
};

class HomeQualityCard extends StatelessWidget {
  final DayQuality? quality;
  final VoidCallback onOpen;

  const HomeQualityCard({super.key, required this.quality, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final q = quality;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 190),
      child: NeuCard(
        radius: 24,
        depth: NeuDepth.m,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const HomeCardIcon(icon: Icons.eco_rounded),
                const SizedBox(width: 10),
                Expanded(child: Text('Chất lượng hôm nay', style: HS.cardTitle)),
              ],
            ),
            if (q == null) ...[
              const SizedBox(height: 12),
              Text(
                'Ghi bữa ăn để Snaf chấm điểm độ cân đối dinh dưỡng của bạn hôm nay.',
                style: HS.body.copyWith(color: kSubtle),
              ),
            ] else
              ..._body(q),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(DayQuality q) {
    final color = _gradeColor[q.grade]!;
    final letter = kGradeLetter[q.grade]!;
    final label = kGradeLabel[q.grade]!;
    final tip = q.tip;
    return [
      const SizedBox(height: 12),
      Semantics(
        label: 'Điểm chất lượng hôm nay ${q.value} trên 100, hạng $letter, '
            '$label, tính từ ${q.scoredMeals} bữa đã chấm.',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    letter,
                    style: HS.baloo.copyWith(
                      fontSize: 28,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: HS.inter.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          style: HS.small.copyWith(color: kSubtle),
                          children: [
                            TextSpan(
                              text: '${q.value}',
                              style: HS.baloo.copyWith(fontSize: 18),
                            ),
                            TextSpan(
                                text: '/100 · từ ${q.scoredMeals} bữa đã chấm'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _ScoreScale(value: q.value, color: color),
          ],
        ),
      ),
      if (tip != null) ...[
        const SizedBox(height: 12),
        Semantics(
          label: '${q.tipIsPositive ? 'Điểm tốt: ' : 'Gợi ý: '}$tip',
          excludeSemantics: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                q.tipIsPositive ? Icons.star_rounded : Icons.lightbulb_rounded,
                size: 18,
                color: q.tipIsPositive ? AppColors.amber700 : kViolet,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(tip, style: HS.body.copyWith(color: kInk)),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerRight,
        child: Transform.translate(
          offset: const Offset(8, 0),
          child: HomeLinkButton(label: 'Xem từng bữa', onTap: onOpen),
        ),
      ),
    ];
  }
}

/// Thanh 0–100 chia vùng theo ngưỡng hạng (40/55/70/85) + vạch điểm hiện tại.
class _ScoreScale extends StatelessWidget {
  final int value;
  final Color color;

  const _ScoreScale({required this.value, required this.color});

  static const _zones = [(0, 40), (40, 55), (55, 70), (70, 85), (85, 100)];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      child: LayoutBuilder(builder: (context, c) {
        final x = c.maxWidth * value.clamp(0, 100) / 100;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 4,
              height: 6,
              child: Row(
                children: [
                  for (var i = 0; i < _zones.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: _zones[i].$2 - _zones[i].$1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: value >= _zones[i].$1
                              ? color.withValues(alpha: 0.25 + i * 0.15)
                              : AppColors.trackLavender,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: (x - 2).clamp(0, c.maxWidth - 4),
              top: 0,
              width: 4,
              height: 14,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: const [
                    BoxShadow(color: Colors.white, spreadRadius: 2),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}
