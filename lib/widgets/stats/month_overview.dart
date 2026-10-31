import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../providers/nutrition_provider.dart';
import '../neu/neu.dart';
import 'month_calendar.dart';
import 'month_summary.dart';

const _kMinMonth = (2020, 1);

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

    final nav = MonthNav(
      month: key,
      onPrev: canPrev ? () => shift(-1) : null,
      onNext: canNext ? () => shift(1) : null,
    );

    final calendar = NeuCard(
      raised: true,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        children: [
          MonthCalendarGrid(
            month: key,
            data: data,
            selectedDate: selectedDate,
            onDaySelected: onDaySelected,
            onLockedTap: onLockedTap,
            onSwipe: shift,
          ),
          const SizedBox(height: 10),
          const MonthLegend(),
        ],
      ),
    );

    final Widget summary;
    if (async.hasError && data == null) {
      final e = async.error;
      summary = MonthMessageCard(
        icon: Icons.cloud_off_rounded,
        message: e is ApiException
            ? e.friendlyMessage
            : AppMessages.loadMonthDataFailed,
        actionLabel: 'Thử lại',
        onAction: () => ref.invalidate(nutritionMonthProvider(key)),
      );
    } else if (data == null) {
      summary = const MonthSummarySkeleton();
    } else {
      summary = MonthSummaryCard(data: data);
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
  }
}

