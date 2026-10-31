import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../widgets/stats/month_overview.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/meal_item_form_sheet.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/stats/stats_common.dart';
import '../../widgets/stats/stats_daily_summary.dart';
import '../../widgets/stats/stats_header.dart';
import '../../widgets/stats/stats_meal_timeline.dart';
import '../../widgets/stats/stats_week_selector.dart';

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

// ─── Màn hình chính ───────────────────────────────────────────────────────────

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  StatsViewMode _viewMode = StatsViewMode.day;

  /// Tháng đang xem ở chế độ Tháng (ngày 1 của tháng).
  DateTime _monthCursor = monthKey(DateTime.now());
  final _weightController = TextEditingController();
  DateTime? _weightLoadedForDate;
  bool _savingWeight = false;

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    AppToast.error(context, message);
  }

  void _syncWeightController(NutritionDayState state) {
    // Đang chờ dữ liệu ngày mới → dayData vẫn là của ngày cũ, chưa sync.
    if (state.isSwitching) return;
    final loadedFor = _weightLoadedForDate;
    if (loadedFor != null && _isSameDay(loadedFor, state.selectedDate)) return;
    _weightLoadedForDate = state.selectedDate;
    final w = state.dayData.weightKg;
    _weightController.text = w != null ? statsFmtNum(w) : '';
  }

  Future<void> _saveWeight(String text, DateTime date) async {
    final trimmed = text.trim().replaceAll(',', '.');
    if (trimmed.isEmpty || _savingWeight) return;
    final value = double.tryParse(trimmed);
    if (value == null || value < 30 || value > 300) {
      _showError('Cân nặng phải từ 30 đến 300 kg.');
      return;
    }
    setState(() => _savingWeight = true);
    try {
      await ref.read(profileRepositoryProvider).updateWeight(date, value);
      ref.invalidate(homeSummaryProvider);
      ref.invalidate(homeDayMapProvider);
      ref.invalidate(nutritionMonthProvider);
      // Refresh cả hồ sơ (health_profiles.weight_kg có thể đổi) lẫn ngày đang
      // xem (weight_logs của ngày đó).
      ref.read(profileNotifierProvider.notifier).refresh().ignore();
      ref.read(nutritionDayNotifierProvider.notifier).refreshSelectedDate().ignore();
    } on ApiException catch (e) {
      _showError(e.friendlyMessage);
    } catch (_) {
      _showError('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _savingWeight = false);
    }
  }

  Future<void> _selectDate(DateTime date) async {
    // Gói Free: ngày ngoài historyDays → mời nâng cấp, không gọi API.
    final ent = ref.read(entitlementsProvider).valueOrNull;
    if (ent != null && !ent.canViewDate(date)) {
      showPaywall(context, PaywallReason.history);
      return;
    }
    try {
      await ref.read(nutritionDayNotifierProvider.notifier).selectDate(date);
    } on ApiException catch (e) {
      if (e.code == 'pro_required') {
        if (mounted) showPaywall(context, PaywallReason.history);
        return;
      }
      _showError(e.friendlyMessage);
    } catch (_) {
      _showError('Không tải được dữ liệu ngày này, vui lòng thử lại.');
    }
  }

  void _setViewMode(StatsViewMode mode, DateTime selectedDate) {
    if (mode == _viewMode) return;
    if (mode == StatsViewMode.month) {
      // Mở lịch ở tháng của ngày đang xem; tải lại để thấy món vừa thêm/sửa.
      _monthCursor = monthKey(selectedDate);
      ref.invalidate(nutritionMonthProvider);
    }
    setState(() => _viewMode = mode);
  }

  /// Bấm một ngày trên lịch tháng → về chế độ Ngày của ngày đó.
  void _openDayFromMonth(DateTime date) {
    setState(() => _viewMode = StatsViewMode.day);
    _selectDate(date);
  }

  Future<void> _openAddItemSheet(MealEntry meal, DateTime selectedDate) {
    return showMealItemFormSheet(context,
        meal: meal, selectedDate: selectedDate);
  }

  Future<void> _openEditItemSheet(
    MealEntry meal,
    MealItem item,
    DateTime selectedDate,
  ) {
    return showMealItemFormSheet(
      context,
      meal: meal,
      selectedDate: selectedDate,
      existingItem: item,
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(nutritionDayNotifierProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: asyncState.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: Color(0xFFA78BFA)),
          ),
          error: (e, _) => _ErrorView(
            message: e is ApiException
                ? e.friendlyMessage
                : 'Không tải được dữ liệu, vui lòng thử lại.',
            onRetry: () => ref.invalidate(nutritionDayNotifierProvider),
          ),
          data: (state) {
            _syncWeightController(state);
            return _buildContent(state);
          },
        ),
      ),
    );
  }

  Widget _buildContent(NutritionDayState state) {
    // 1. Header: ngày + toggle Ngày/Tháng
    final header = StatsHeaderRow(
      date: state.selectedDate,
      title: _viewMode == StatsViewMode.month ? 'Thống kê tháng' : null,
      viewMode: _viewMode,
      onViewModeChanged: (mode) => _setViewMode(mode, state.selectedDate),
    );

    if (_viewMode == StatsViewMode.month) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 16),
            MonthOverview(
              month: _monthCursor,
              selectedDate: state.selectedDate,
              onMonthChanged: (m) => setState(() => _monthCursor = m),
              onDaySelected: _openDayFromMonth,
              onLockedTap: () => showPaywall(context, PaywallReason.history),
            ),
          ],
        ),
      );
    }

    // 2. Bộ chọn ngày trong tuần
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    final weekSelector = StatsWeekDaySelector(
      selectedDate: state.selectedDate,
      onDateSelected: _selectDate,
      isLocked: (d) => ent != null && !ent.canViewDate(d),
    );

    // Phần phụ thuộc dữ liệu ngày: mờ + khoá thao tác khi đang tải ngày mới
    // (dayData lúc đó vẫn là ngày cũ — tránh thêm/sửa món nhầm ngày).
    Widget dayBound(Widget child) =>
        StatsDaySwitchFade(switching: state.isSwitching, child: child);

    // 3. Card tóm tắt dinh dưỡng ngày
    final summaryCard = dayBound(StatsDailySummaryCard(
      summary: state.dayData.summary,
      targets: state.dayData.targets,
      weightController: _weightController,
      savingWeight: _savingWeight,
      onWeightSubmitted: (v) => _saveWeight(v, state.selectedDate),
    ));

    // 4. Nút "Xem đề xuất"
    final suggestionButton =
        dayBound(StatsSuggestionButton(selectedDate: state.selectedDate));

    // 5. Timeline bữa ăn
    final timeline = dayBound(StatsMealTimeline(
      meals: state.dayData.meals,
      selectedDate: state.selectedDate,
      onAddItem: _openAddItemSheet,
      onEditItem: _openEditItemSheet,
    ));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 16),
          weekSelector,
          const SizedBox(height: 20),
          summaryCard,
          const SizedBox(height: 16),
          suggestionButton,
          const SizedBox(height: 28),
          timeline,
        ],
      ),
    );
  }
}

// ─── Trạng thái lỗi (có nút thử lại) ─────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 40, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  color: const Color(0xFF6B7280), fontSize: 14),
            ),
            const SizedBox(height: 16),
            NeuButton(
              onPressed: onRetry,
              tone: NeuTones.violetPink,
              width: 160,
              height: 46,
              child: Text('Thử lại', style: StatsText.button),
            ),
          ],
        ),
      ),
    );
  }
}

