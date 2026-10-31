import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/daily_nutrition.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'month_style.dart';

// ─── Thanh chuyển tháng ───────────────────────────────────────────────────────

class MonthNav extends StatelessWidget {
  final DateTime month;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const MonthNav({super.key, required this.month, this.onPrev, this.onNext});

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, VoidCallback? onTap, String tip) => Opacity(
          opacity: onTap == null ? 0.35 : 1,
          child: NeuIconButton(
            icon: icon,
            onPressed: onTap,
            tone: NeuTones.dayChip,
            size: 38,
            iconSize: 22,
            iconColor: kMonthViolet,
            tooltip: tip,
          ),
        );

    return Row(
      children: [
        arrow(Icons.chevron_left_rounded, onPrev, 'Tháng trước'),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              'Tháng ${month.month}, ${month.year}',
              key: ValueKey(month),
              textAlign: TextAlign.center,
              style: MonthText.month,
            ),
          ),
        ),
        arrow(Icons.chevron_right_rounded, onNext, 'Tháng sau'),
      ],
    );
  }
}

// ─── Lưới lịch ────────────────────────────────────────────────────────────────

class MonthCalendarGrid extends StatefulWidget {
  final DateTime month;
  final NutritionMonthData? data;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onLockedTap;

  /// Vuốt ngang: -1 = tháng trước, 1 = tháng sau.
  final ValueChanged<int> onSwipe;

  const MonthCalendarGrid({
    super.key,
    required this.month,
    required this.data,
    required this.selectedDate,
    required this.onDaySelected,
    required this.onLockedTap,
    required this.onSwipe,
  });

  @override
  State<MonthCalendarGrid> createState() => _MonthCalendarGridState();
}

class _MonthCalendarGridState extends State<MonthCalendarGrid> {
  double _dragDx = 0;

  static const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final dx = _dragDx;
    _dragDx = 0;
    final fling = v.abs() >= 250;
    if (!fling && dx.abs() < 48) return;
    widget.onSwipe((fling ? v : dx) > 0 ? -1 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = month.weekday - 1; // tuần bắt đầu từ Thứ Hai
    final rows = ((leading + daysInMonth) / 7).ceil();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sel = widget.selectedDate;
    final selected = DateTime(sel.year, sel.month, sel.day);
    final data = widget.data;
    final byDay = <int, MonthDaySummary>{
      if (data != null)
        for (final d in data.days) d.date.day: d,
    };
    final target = data?.targets?.calories;

    Widget cell(int index) {
      final dayNum = index - leading + 1;
      if (dayNum < 1 || dayNum > daysInMonth) return const SizedBox.shrink();
      final date = DateTime(month.year, month.month, dayNum);
      final summary = byDay[dayNum];
      final locked = summary?.locked ?? false;
      return MonthDayCell(
        date: date,
        summary: summary,
        targetCalories: target,
        isToday: date == today,
        isSelected: date == selected,
        isFuture: date.isAfter(today),
        onTap: locked ? widget.onLockedTap : () => widget.onDaySelected(date),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _dragDx = 0,
      onHorizontalDragUpdate: (d) => _dragDx += d.primaryDelta ?? 0,
      onHorizontalDragEnd: _onDragEnd,
      child: Column(
        children: [
          Row(
            children: [
              for (final w in _weekdays)
                Expanded(
                  child:
                      Text(w, textAlign: TextAlign.center, style: MonthText.weekday),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Dữ liệu chưa về → lịch vẫn hiện số ngày, mờ nhẹ.
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: data == null ? 0.55 : 1,
            child: Column(
              children: [
                for (var r = 0; r < rows; r++)
                  Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(2.5),
                              child: cell(r * 7 + c),
                            ),
                          ),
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

class MonthDayCell extends StatelessWidget {
  final DateTime date;
  final MonthDaySummary? summary;
  final double? targetCalories;
  final bool isToday;
  final bool isSelected;
  final bool isFuture;
  final VoidCallback onTap;

  const MonthDayCell({
    super.key,
    required this.date,
    required this.summary,
    required this.targetCalories,
    required this.isToday,
    required this.isSelected,
    required this.isFuture,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final locked = s?.locked ?? false;
    final hasData = s?.hasData ?? false;
    final calories = s?.totals?.calories ?? 0;
    final level = hasData ? MonthDayLevel.of(calories, targetCalories) : null;
    final target = targetCalories;
    final progress = !hasData
        ? 0.0
        : (target == null || target <= 0)
            ? 1.0
            : (calories / target).clamp(0.06, 1.0);

    final numberColor = locked || isFuture
        ? AppColors.grayDot
        : isSelected
            ? Colors.white
            : isToday
                ? kMonthViolet
                : kMonthInk;

    final label = StringBuffer('Ngày ${date.day}');
    if (locked) {
      label.write(', cần gói Pro');
    } else if (hasData) {
      label.write(', ${monthFmt0(calories)} kcal, ${level!.label}');
    } else if (!isFuture) {
      label.write(', chưa ghi');
    }

    return Semantics(
      button: !isFuture,
      selected: isSelected,
      label: label.toString(),
      excludeSemantics: true,
      child: InkResponse(
        onTap: isFuture ? null : onTap,
        radius: 28,
        child: CustomPaint(
          painter: MonthRingPainter(
            progress: progress.toDouble(),
            color: level?.color,
            fill: isSelected ? kMonthViolet : null,
            todayOutline: isToday && !isSelected,
          ),
          child: Center(
            child: locked
                ? const Icon(Icons.lock_rounded,
                    size: 13, color: AppColors.grayDot)
                : Text(
                    '${date.day}',
                    style: GoogleFonts.baloo2(
                      fontSize: 14.5,
                      fontWeight: isToday || isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: numberColor,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Vòng tiến độ calo quanh số ngày: rãnh nhạt + cung màu theo mức đạt.
class MonthRingPainter extends CustomPainter {
  final double progress;
  final Color? color;
  final Color? fill;
  final bool todayOutline;

  const MonthRingPainter({
    required this.progress,
    required this.color,
    required this.fill,
    required this.todayOutline,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final stroke = math.max(2.5, size.shortestSide * 0.075);
    final radius = size.shortestSide / 2 - stroke / 2 - 0.5;

    if (fill != null) {
      canvas.drawCircle(center, radius - stroke, Paint()..color = fill!);
    } else if (todayOutline) {
      canvas.drawCircle(
        center,
        radius - stroke,
        Paint()..color = AppColors.secondaryA12,
      );
    }

    final c = color;
    if (c == null || progress <= 0) return;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, ring..color = c.withValues(alpha: 0.18));
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      ring..color = c,
    );
  }

  @override
  bool shouldRepaint(MonthRingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.fill != fill ||
      old.todayOutline != todayOutline;
}

class MonthLegend extends StatelessWidget {
  const MonthLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(MonthDayLevel l) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: l.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(l.label, style: MonthText.legend),
          ],
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 4,
      children: [
        item(MonthDayLevel.onTarget),
        item(MonthDayLevel.under),
        item(MonthDayLevel.over),
      ],
    );
  }
}
