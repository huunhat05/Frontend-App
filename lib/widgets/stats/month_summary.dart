import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/daily_nutrition.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'month_style.dart';

// ─── Thẻ tổng quan tháng ──────────────────────────────────────────────────────

class MonthSummaryCard extends StatelessWidget {
  final NutritionMonthData data;

  const MonthSummaryCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.loggedDays == 0) {
      return const MonthMessageCard(
        icon: Icons.event_note_rounded,
        message: 'Tháng này chưa ghi bữa ăn nào.\n'
            'Bấm vào một ngày trên lịch để bắt đầu ghi.',
      );
    }

    final targets = data.targets;
    final avg = data.average;
    final now = DateTime.now();
    final isCurrentMonth =
        data.month.year == now.year && data.month.month == now.month;
    // Tháng hiện tại chỉ tính tới hôm nay, không tính các ngày chưa tới.
    final countable = isCurrentMonth ? now.day : data.days.length;
    final onTargetDays = targets == null
        ? null
        : data.days
            .where((d) =>
                d.hasData &&
                MonthDayLevel.of(d.totals!.calories, targets.calories) ==
                    MonthDayLevel.onTarget)
            .length;

    final weights = [
      for (final d in data.days)
        if (d.weightKg != null) d.weightKg!,
    ];

    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tổng quan tháng ${data.month.month}', style: MonthText.cardTitle),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: '${data.loggedDays}',
                  unit: '/$countable ngày',
                  label: 'Đã ghi',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  value: monthFmt0(avg.calories),
                  unit: targets != null
                      ? '/${monthFmt0(targets.calories)} kcal'
                      : 'kcal',
                  label: 'TB mỗi ngày',
                ),
              ),
              if (onTargetDays != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    value: '$onTargetDays',
                    unit: 'ngày',
                    label: 'Đạt mục tiêu',
                    valueColor: MonthDayLevel.onTarget.color,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Text('Trung bình mỗi ngày đã ghi', style: MonthText.cardTitle),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Chất béo',
            value: avg.fatG,
            target: targets?.fatG,
            color: AppColors.amber400,
          ),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Tinh bột',
            value: avg.carbsG,
            target: targets?.carbsG,
            color: AppColors.emerald400,
          ),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Protein',
            value: avg.proteinG,
            target: targets?.proteinG,
            color: AppColors.violet400,
          ),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.local_fire_department_rounded,
            label: 'Tổng calo cả tháng',
            value: '${monthFmt0(data.totals.calories)} kcal',
          ),
          if (weights.isNotEmpty) ...[
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.monitor_weight_rounded,
              label: 'Cân nặng',
              value: _weightText(weights),
            ),
          ],
        ],
      ),
    );
  }

  static String _weightText(List<double> weights) {
    final first = weights.first;
    final last = weights.last;
    if (weights.length == 1) return '${monthFmt1(last)} kg';
    final diff = last - first;
    final sign = diff > 0 ? '+' : '';
    final change = diff.abs() < 0.05 ? 'không đổi' : '$sign${monthFmt1(diff)} kg';
    return '${monthFmt1(first)} → ${monthFmt1(last)} kg ($change)';
  }
}

class _StatTile extends StatelessWidget {
  final String value;
  final String unit;
  final String label;
  final Color? valueColor;

  const _StatTile({
    required this.value,
    required this.unit,
    required this.label,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return NeuSurface(
      tone: NeuTones.mainWhite,
      radius: 18,
      depth: NeuDepth.s,
      flat: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: valueColor == null
                    ? MonthText.statValue
                    : MonthText.statValue.copyWith(color: valueColor),
              ),
            ),
            Text(unit,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MonthText.statUnit),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MonthText.statLabel),
          ],
        ),
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final double? target;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = target;
    final ratio = (t == null || t <= 0) ? 0.0 : (value / t).clamp(0.0, 1.0);
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: MonthText.body)),
            Text(
              t != null ? '${monthFmt0(value)}/${monthFmt0(t)}g' : '${monthFmt0(value)}g',
              style: MonthText.bodyStrong,
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: color.withValues(alpha: 0.18)),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio.toDouble()),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.violet400),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: MonthText.body)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: MonthText.bodyStrong,
          ),
        ),
      ],
    );
  }
}

class MonthMessageCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const MonthMessageCard({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      child: Column(
        children: [
          Icon(icon, size: 34, color: AppColors.violet400),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center, style: MonthText.body),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            NeuButton(
              onPressed: onAction,
              tone: NeuTones.violetPink,
              width: 150,
              height: 44,
              child: Text(
                actionLabel!,
                style: GoogleFonts.baloo2(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: NeuTones.violetPink.onColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MonthSummarySkeleton extends StatelessWidget {
  const MonthSummarySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const NeuCard(
      tone: NeuTones.lavenderCard,
      padding: EdgeInsets.symmetric(vertical: 54),
      child: Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: AppColors.violet400,
          ),
        ),
      ),
    );
  }
}
