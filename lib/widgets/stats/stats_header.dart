import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../neu/neu.dart';
import 'stats_common.dart';

/// Chế độ xem của màn Thống kê.
enum StatsViewMode { day, month }

// DateTime.weekday: 1=Thứ Hai ... 6=Thứ Bảy, 7=Chủ Nhật
const _kHeaderWeekday = {
  1: 'Thứ 2',
  2: 'Thứ 3',
  3: 'Thứ 4',
  4: 'Thứ 5',
  5: 'Thứ 6',
  6: 'Thứ 7',
  7: 'Chủ Nhật',
};

// ─── 1. Header ────────────────────────────────────────────────────────────────

class StatsHeaderRow extends StatelessWidget {
  final DateTime date;

  /// Thay cho nhãn ngày (dùng ở chế độ Tháng).
  final String? title;
  final StatsViewMode viewMode;
  final ValueChanged<StatsViewMode> onViewModeChanged;

  const StatsHeaderRow({
    super.key,
    required this.date,
    this.title,
    required this.viewMode,
    required this.onViewModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final weekdayLabel = _kHeaderWeekday[date.weekday] ?? '';
    final dateLabel = DateFormat('dd/MM').format(date);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            title ?? '$weekdayLabel, $dateLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StatsText.header,
          ),
        ),
        const SizedBox(width: 8),
        _ViewToggle(
          current: viewMode,
          onChanged: onViewModeChanged,
        ),
      ],
    );
  }
}

// Pill segmented toggle Ngày / Tháng
class _ViewToggle extends StatelessWidget {
  final StatsViewMode current;
  final ValueChanged<StatsViewMode> onChanged;

  const _ViewToggle({required this.current, required this.onChanged});

  static const _options = [
    (StatsViewMode.day, 'Ngày'),
    (StatsViewMode.month, 'Tháng'),
  ];

  @override
  Widget build(BuildContext context) {
    // Neu segmented: rãnh lõm + thumb violet trượt. Cao 38 (spec 54 dành
    // cho form auth — quá lớn cho header này).
    return SizedBox(
      width: 132,
      child: NeuSegmented<StatsViewMode>(
        options: _options,
        value: current,
        onChanged: onChanged,
        height: 38,
        main: true,
        thumbTone: NeuTones.violet,
        selectedStyle: StatsText.toggleOn,
        unselectedStyle: StatsText.toggleOff,
      ),
    );
  }
}

