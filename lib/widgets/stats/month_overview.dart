import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../data/models/daily_nutrition.dart';
import '../../providers/nutrition_provider.dart';
import '../../utils/responsive.dart';
import '../neu/neu.dart';

// ─── Mức calo của 1 ngày so với mục tiêu ──────────────────────────────────────

enum _DayLevel {
  under('Thiếu', Color(0xFFF59E0B)),
  onTarget('Đạt', Color(0xFF10B981)),
  over('Vượt', Color(0xFFF43F5E)),

  /// Có ghi nhưng hồ sơ chưa có mục tiêu để so.
  logged('Đã ghi', Color(0xFFA78BFA));

  final String label;
  final Color color;
  const _DayLevel(this.label, this.color);

  /// Đạt = trong khoảng 85%–110% mục tiêu calo.
  static _DayLevel of(double calories, double? target) {
    if (target == null || target <= 0) return logged;
    final ratio = calories / target;
    if (ratio < 0.85) return under;
    if (ratio > 1.10) return over;
    return onTarget;
  }
}

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);
const _kFaint = Color(0xFF9CA3AF);
const _kViolet = Color(0xFF7C3AED);
const _kMinMonth = (2020, 1);

String _fmt0(double v) => v.round().toString();
String _fmt1(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _T {
  static final month = GoogleFonts.baloo2(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: _kInk,
  );
  static final weekday = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: _kFaint,
  );
  static final cardTitle = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF4B5563),
  );
  static final statValue = GoogleFonts.baloo2(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.1,
  );
  static final statUnit = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: _kFaint,
  );
  static final statLabel = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: _kMuted,
  );
  static final body = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: _kMuted,
    height: 1.4,
  );
  static final bodyStrong = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: _kInk,
  );
  static final legend = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: _kMuted,
  );
}

/// Chế độ Tháng của tab Stats: lịch cả tháng (mỗi ngày một vòng tiến độ calo
/// so với mục tiêu) + thẻ tổng quan tháng. Bấm một ngày → [onDaySelected]
/// (màn cha chuyển về chế độ Ngày).
class MonthOverview extends ConsumerWidget {
  /// Ngày bất kỳ trong tháng đang xem.
  final DateTime month;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;

  /// Bấm vào ngày bị khoá theo gói (mở paywall).
  final VoidCallback onLockedTap;

  const MonthOverview({
    super.key,
    required this.month,
    required this.selectedDate,
    required this.onMonthChanged,
    required this.onDaySelected,
    required this.onLockedTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = monthKey(month);
    final async = ref.watch(nutritionMonthProvider(key));
    final data = async.valueOrNull;

    final now = DateTime.now();
    final canNext = key.isBefore(DateTime(now.year, now.month));
    final canPrev = key.isAfter(DateTime(_kMinMonth.$1, _kMinMonth.$2));

    void shift(int delta) {
      if (delta > 0 ? !canNext : !canPrev) return;
      onMonthChanged(DateTime(key.year, key.month + delta));
    }

    final nav = _MonthNav(
      month: key,
      onPrev: canPrev ? () => shift(-1) : null,
      onNext: canNext ? () => shift(1) : null,
    );

    final calendar = NeuCard(
      raised: true,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        children: [
          _CalendarGrid(
            month: key,
            data: data,
            selectedDate: selectedDate,
            onDaySelected: onDaySelected,
            onLockedTap: onLockedTap,
            onSwipe: shift,
          ),
          const SizedBox(height: 10),
          const _Legend(),
        ],
      ),
    );

    final Widget summary;
    if (async.hasError && data == null) {
      final e = async.error;
      summary = _MessageCard(
        icon: Icons.cloud_off_rounded,
        message: e is ApiException
            ? e.friendlyMessage
            : 'Không tải được dữ liệu tháng này.',
        actionLabel: 'Thử lại',
        onAction: () => ref.invalidate(nutritionMonthProvider(key)),
      );
    } else if (data == null) {
      summary = const _SummarySkeleton();
    } else {
      summary = _MonthSummaryCard(data: data);
    }

    return LayoutBuilder(
      builder: (context, c) {
        // Màn rộng: lịch trái | tổng quan phải.
        if (c.maxWidth >= kWideContentWidth) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  children: [nav, const SizedBox(height: 14), calendar],
                ),
              ),
              const SizedBox(width: 32),
              Expanded(flex: 5, child: summary),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            nav,
            const SizedBox(height: 14),
            calendar,
            const SizedBox(height: 18),
            summary,
          ],
        );
      },
    );
  }
}

// ─── Thanh chuyển tháng ───────────────────────────────────────────────────────

class _MonthNav extends StatelessWidget {
  final DateTime month;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  const _MonthNav({required this.month, this.onPrev, this.onNext});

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
            iconColor: _kViolet,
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
              style: _T.month,
            ),
          ),
        ),
        arrow(Icons.chevron_right_rounded, onNext, 'Tháng sau'),
      ],
    );
  }
}

// ─── Lưới lịch ────────────────────────────────────────────────────────────────

class _CalendarGrid extends StatefulWidget {
  final DateTime month;
  final NutritionMonthData? data;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDaySelected;
  final VoidCallback onLockedTap;

  /// Vuốt ngang: -1 = tháng trước, 1 = tháng sau.
  final ValueChanged<int> onSwipe;

  const _CalendarGrid({
    required this.month,
    required this.data,
    required this.selectedDate,
    required this.onDaySelected,
    required this.onLockedTap,
    required this.onSwipe,
  });

  @override
  State<_CalendarGrid> createState() => _CalendarGridState();
}

class _CalendarGridState extends State<_CalendarGrid> {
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
      return _DayCell(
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
                      Text(w, textAlign: TextAlign.center, style: _T.weekday),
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

class _DayCell extends StatelessWidget {
  final DateTime date;
  final MonthDaySummary? summary;
  final double? targetCalories;
  final bool isToday;
  final bool isSelected;
  final bool isFuture;
  final VoidCallback onTap;

  const _DayCell({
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
    final level = hasData ? _DayLevel.of(calories, targetCalories) : null;
    final target = targetCalories;
    final progress = !hasData
        ? 0.0
        : (target == null || target <= 0)
            ? 1.0
            : (calories / target).clamp(0.06, 1.0);

    final numberColor = locked || isFuture
        ? const Color(0xFFC4C4CF)
        : isSelected
            ? Colors.white
            : isToday
                ? _kViolet
                : _kInk;

    final label = StringBuffer('Ngày ${date.day}');
    if (locked) {
      label.write(', cần gói Pro');
    } else if (hasData) {
      label.write(', ${_fmt0(calories)} kcal, ${level!.label}');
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
          painter: _RingPainter(
            progress: progress.toDouble(),
            color: level?.color,
            fill: isSelected ? _kViolet : null,
            todayOutline: isToday && !isSelected,
          ),
          child: Center(
            child: locked
                ? const Icon(Icons.lock_rounded,
                    size: 13, color: Color(0xFFC4C4CF))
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
class _RingPainter extends CustomPainter {
  final double progress;
  final Color? color;
  final Color? fill;
  final bool todayOutline;

  const _RingPainter({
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
        Paint()..color = const Color(0x1F7C3AED),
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
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.fill != fill ||
      old.todayOutline != todayOutline;
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(_DayLevel l) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: l.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(l.label, style: _T.legend),
          ],
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 4,
      children: [
        item(_DayLevel.onTarget),
        item(_DayLevel.under),
        item(_DayLevel.over),
      ],
    );
  }
}

// ─── Thẻ tổng quan tháng ──────────────────────────────────────────────────────

class _MonthSummaryCard extends StatelessWidget {
  final NutritionMonthData data;

  const _MonthSummaryCard({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.loggedDays == 0) {
      return const _MessageCard(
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
                _DayLevel.of(d.totals!.calories, targets.calories) ==
                    _DayLevel.onTarget)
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
          Text('Tổng quan tháng ${data.month.month}', style: _T.cardTitle),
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
                  value: _fmt0(avg.calories),
                  unit: targets != null
                      ? '/${_fmt0(targets.calories)} kcal'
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
                    valueColor: _DayLevel.onTarget.color,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Text('Trung bình mỗi ngày đã ghi', style: _T.cardTitle),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Chất béo',
            value: avg.fatG,
            target: targets?.fatG,
            color: const Color(0xFFFBBF24),
          ),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Tinh bột',
            value: avg.carbsG,
            target: targets?.carbsG,
            color: const Color(0xFF34D399),
          ),
          const SizedBox(height: 10),
          _MacroBar(
            label: 'Protein',
            value: avg.proteinG,
            target: targets?.proteinG,
            color: const Color(0xFFA78BFA),
          ),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.local_fire_department_rounded,
            label: 'Tổng calo cả tháng',
            value: '${_fmt0(data.totals.calories)} kcal',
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
    if (weights.length == 1) return '${_fmt1(last)} kg';
    final diff = last - first;
    final sign = diff > 0 ? '+' : '';
    final change = diff.abs() < 0.05 ? 'không đổi' : '$sign${_fmt1(diff)} kg';
    return '${_fmt1(first)} → ${_fmt1(last)} kg ($change)';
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
                    ? _T.statValue
                    : _T.statValue.copyWith(color: valueColor),
              ),
            ),
            Text(unit,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _T.statUnit),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _T.statLabel),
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
            Expanded(child: Text(label, style: _T.body)),
            Text(
              t != null ? '${_fmt0(value)}/${_fmt0(t)}g' : '${_fmt0(value)}g',
              style: _T.bodyStrong,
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
        Icon(icon, size: 18, color: const Color(0xFFA78BFA)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: _T.body)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: _T.bodyStrong,
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageCard({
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
          Icon(icon, size: 34, color: const Color(0xFFA78BFA)),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center, style: _T.body),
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

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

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
            color: Color(0xFFA78BFA),
          ),
        ),
      ),
    );
  }
}
