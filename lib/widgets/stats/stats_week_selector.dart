import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

const _kChipWeekday = {
  1: 'TH 2',
  2: 'TH 3',
  3: 'TH 4',
  4: 'TH 5',
  5: 'TH 6',
  6: 'TH 7',
  7: 'CN',
};

// ─── 2. Bộ chọn ngày trong tuần ──────────────────────────────────────────────

/// Làm mờ + khoá thao tác phần nội dung khi đang chờ dữ liệu ngày mới.
class StatsDaySwitchFade extends StatelessWidget {
  final bool switching;
  final Widget child;

  const StatsDaySwitchFade({super.key, required this.switching, required this.child});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: switching,
      child: AnimatedOpacity(
        opacity: switching ? 0.45 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: child,
      ),
    );
  }
}

/// Hàng 7 ngày: bấm chip để chọn ngày; vuốt ngang để
/// sang tuần trước/sau; phím ←/→ đổi ngày, Shift+←/→ đổi tuần.
class StatsWeekDaySelector extends StatefulWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  /// Ngày bị khoá theo gói (Free chỉ xem N ngày gần nhất).
  final bool Function(DateTime day) isLocked;

  const StatsWeekDaySelector({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    required this.isLocked,
  });

  @override
  State<StatsWeekDaySelector> createState() => _StatsWeekDaySelectorState();
}

class _StatsWeekDaySelectorState extends State<StatsWeekDaySelector> {
  /// Hướng trượt của lần đổi tuần gần nhất: 1 = sang tuần sau, -1 = tuần trước.
  int _direction = 1;
  double _dragDx = 0;

  static DateTime _norm(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Lấy 7 ngày của tuần chứa [date] (bắt đầu từ Thứ Hai). Dùng DateTime(y,m,d)
  /// thay vì cộng Duration để không lệch ngày quanh giờ mùa hè (DST).
  static List<DateTime> _weekDays(DateTime date) {
    final d = _norm(date);
    return List.generate(
      7,
      (i) => DateTime(d.year, d.month, d.day - (d.weekday - 1) + i),
    );
  }

  @override
  void didUpdateWidget(covariant StatsWeekDaySelector old) {
    super.didUpdateWidget(old);
    final prev = _weekDays(old.selectedDate).first;
    final next = _weekDays(widget.selectedDate).first;
    if (next != prev) _direction = next.isAfter(prev) ? 1 : -1;
  }

  void _shiftDays(int days) {
    final d = _norm(widget.selectedDate);
    widget.onDateSelected(DateTime(d.year, d.month, d.day + days));
  }

  void _onDragEnd(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    final dx = _dragDx;
    _dragDx = 0;
    // Vuốt đủ nhanh hoặc đủ xa mới đổi tuần — chạm nhẹ không bị nhảy tuần.
    final fling = v.abs() >= 250;
    if (!fling && dx.abs() < 48) return;
    final goingBack = (fling ? v : dx) > 0;
    _shiftDays(goingBack ? -7 : 7);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final step = HardwareKeyboard.instance.isShiftPressed ? 7 : 1;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _shiftDays(-step);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _shiftDays(step);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final days = _weekDays(widget.selectedDate);
    final todayNorm = _norm(DateTime.now());
    final selectedNorm = _norm(widget.selectedDate);
    final dir = _direction.toDouble();
    final rowKey = ValueKey(days.first);

    final row = Row(
      key: rowKey,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((day) {
        return _DayChip(
          day: day,
          isSelected: day == selectedNorm,
          isToday: day == todayNorm,
          locked: widget.isLocked(day),
          onTap: () => widget.onDateSelected(day),
        );
      }).toList(),
    );

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _dragDx = 0,
        onHorizontalDragUpdate: (d) => _dragDx += d.primaryDelta ?? 0,
        onHorizontalDragEnd: _onDragEnd,
        // Clip nới rộng để không cắt mất bóng neu của chip ở mép.
        child: ClipRect(
          clipper: const _InflatedClipper(12),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.center,
              children: [...previous, if (current != null) current],
            ),
            // Closure mới mỗi build → AnimatedSwitcher dựng lại transition cho
            // cả tuần cũ đang rời đi, nên hướng trượt luôn đúng.
            transitionBuilder: (child, animation) {
              final incoming = child.key == rowKey;
              final begin = Offset(incoming ? dir : -dir, 0);
              return SlideTransition(
                position:
                    Tween(begin: begin, end: Offset.zero).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: row,
          ),
        ),
      ),
    );
  }
}

class _InflatedClipper extends CustomClipper<Rect> {
  final double amount;
  const _InflatedClipper(this.amount);

  @override
  Rect getClip(Size size) => (Offset.zero & size).inflate(amount);

  @override
  bool shouldReclip(_InflatedClipper old) => old.amount != amount;
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final bool locked;
  final VoidCallback onTap;

  const _DayChip({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final weekdayAbbr = _kChipWeekday[day.weekday] ?? '';
    final dayNum = day.day.toString();

    if (locked) {
      // Ngày ngoài phạm vi gói Free: mờ + ổ khoá, bấm vẫn được (mở paywall).
      return Semantics(
        label: '$weekdayAbbr $dayNum, cần gói Pro',
        child: NeuChip(
          onTap: onTap,
          selected: false,
          width: 40,
          height: 58,
          radius: NeuRadius.tag,
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(weekdayAbbr,
                  style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lavenderIcon)),
              const SizedBox(height: 4),
              const Icon(Icons.lock_rounded,
                  size: 16, color: AppColors.weekChevron),
            ],
          ),
        ),
      );
    }

    // Neu chip: chưa chọn = dayChip, chọn = violet (giữ gradient gốc).
    return NeuChip(
      onTap: onTap,
      selected: isSelected,
      width: 40,
      height: 58,
      radius: NeuRadius.tag,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            weekdayAbbr,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? NeuTones.violet.onColor
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dayNum,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? NeuTones.violet.onColor
                  : (isToday
                      ? AppColors.gradientEnd
                      : AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

