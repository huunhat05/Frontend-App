import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/daily_nutrition.dart';
import '../../data/models/health_profile.dart';
import '../../data/models/meal_entry.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../widgets/stats/month_overview.dart';
import '../../utils/responsive.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/meal_item_form_sheet.dart';
import '../../widgets/nutrition/meal_score_card.dart';
import '../../widgets/nutrition/suggestions_sheet.dart';
import '../../widgets/app_toast.dart';

// Static TextStyle cache cho các phần neu (heading/nút/chip = Baloo 2).
class _StS {
  static final header = GoogleFonts.baloo2(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F2937),
  );
  // Chữ trên nền neu tím nhạt dùng onColor (tím đậm) — chữ trắng gần như
  // không đọc được trên nền pastel.
  static final toggleOn = GoogleFonts.baloo2(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: NeuTones.violet.onColor,
  );
  static final toggleOff = GoogleFonts.baloo2(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF9CA3AF),
  );
  static final button = GoogleFonts.baloo2(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: NeuTones.violetPink.onColor,
  );
  static final sectionTitle = GoogleFonts.baloo2(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F2937),
    height: 1.2,
  );
  // PC: tiêu đề trang cỡ lớn, cùng cỡ với PageHeader của các trang khác.
  static final headerLarge = GoogleFonts.baloo2(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F2937),
    height: 1.15,
  );
}

// ─── Màu pastel cục bộ cho màn nutrition tracking ────────────────────────────
// Giữ riêng ở đây — không import từ nutrition_result_screen (private) để tránh
// tạo coupling; nhân bản vài hằng là ổn hơn là export file-private consts.

// Màu chấm nhận diện từng bữa trong thẻ bữa ăn
const _kBreakfastGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF67E8F9), Color(0xFF38BDF8)],
);
const _kLunchGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFDE68A), Color(0xFFFBBF24)],
);
const _kDinnerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFDA4AF), Color(0xFFF472B6)],
);
const _kSnackGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF6EE7B7), Color(0xFF34D399)],
);

// ─── Ánh xạ tiếng Việt ────────────────────────────────────────────────────────
// Dùng map thủ công để tránh phụ thuộc vào initializeDateFormatting('vi')
// (không có trong codebase hiện tại và dễ crash nếu thiếu).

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

const _kChipWeekday = {
  1: 'TH 2',
  2: 'TH 3',
  3: 'TH 4',
  4: 'TH 5',
  5: 'TH 6',
  6: 'TH 7',
  7: 'CN',
};

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _fmtNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

// ─── Chế độ xem ───────────────────────────────────────────────────────────────

enum _ViewMode { day, month }

// ─── Màn hình chính ───────────────────────────────────────────────────────────

/// Bề ngang tối thiểu của cột bữa ăn (bản PC) để xếp được lưới 2 cột.
const double _kMealGridMinWidth = 600;

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  _ViewMode _viewMode = _ViewMode.day;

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
    _weightController.text = w != null ? _fmtNum(w) : '';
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
      // Refresh cả hồ sơ (health_profiles.weight_kg có thể đổi) lẫn ngày đang
      // xem (weight_logs của ngày đó).
      await Future.wait([
        ref.read(profileNotifierProvider.notifier).refresh(),
        ref.read(nutritionDayNotifierProvider.notifier).refreshSelectedDate(),
      ]);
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

  void _setViewMode(_ViewMode mode, DateTime selectedDate) {
    if (mode == _viewMode) return;
    if (mode == _ViewMode.month) {
      // Mở lịch ở tháng của ngày đang xem; tải lại để thấy món vừa thêm/sửa.
      _monthCursor = monthKey(selectedDate);
      ref.invalidate(nutritionMonthProvider);
    }
    setState(() => _viewMode = mode);
  }

  /// Bấm một ngày trên lịch tháng → về chế độ Ngày của ngày đó.
  void _openDayFromMonth(DateTime date) {
    setState(() => _viewMode = _ViewMode.day);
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
    final header = _HeaderRow(
      date: state.selectedDate,
      title: _viewMode == _ViewMode.month ? 'Thống kê tháng' : null,
      viewMode: _viewMode,
      onViewModeChanged: (mode) => _setViewMode(mode, state.selectedDate),
    );

    if (_viewMode == _ViewMode.month) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= kWideContentWidth;
          return SingleChildScrollView(
            padding: wide
                ? const EdgeInsets.fromLTRB(28, 24, 28, 40)
                : const EdgeInsets.fromLTRB(20, 20, 20, 40),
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
                  onLockedTap: () =>
                      showPaywall(context, PaywallReason.history),
                ),
              ],
            ),
          );
        },
      );
    }

    // 2. Bộ chọn ngày trong tuần
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    final weekSelector = _WeekDaySelector(
      selectedDate: state.selectedDate,
      onDateSelected: _selectDate,
      isLocked: (d) => ent != null && !ent.canViewDate(d),
    );

    // Phần phụ thuộc dữ liệu ngày: mờ + khoá thao tác khi đang tải ngày mới
    // (dayData lúc đó vẫn là ngày cũ — tránh thêm/sửa món nhầm ngày).
    Widget dayBound(Widget child) =>
        _DaySwitchFade(switching: state.isSwitching, child: child);

    // 3. Card tóm tắt dinh dưỡng ngày
    final summaryCard = dayBound(_DailySummaryCard(
      summary: state.dayData.summary,
      targets: state.dayData.targets,
      weightController: _weightController,
      savingWeight: _savingWeight,
      onWeightSubmitted: (v) => _saveWeight(v, state.selectedDate),
    ));

    // 4. Nút "Xem đề xuất"
    final suggestionButton =
        dayBound(_SuggestionButton(selectedDate: state.selectedDate));

    // 5. Timeline bữa ăn
    final timeline = dayBound(_MealTimeline(
      meals: state.dayData.meals,
      selectedDate: state.selectedDate,
      onAddItem: _openAddItemSheet,
      onEditItem: _openEditItemSheet,
    ));

    return LayoutBuilder(
      builder: (context, constraints) {
        // PC: tiêu đề trải hết bề ngang; cột trái cố định (chọn ngày, tổng
        // quan, gợi ý) | bên phải các bữa xếp lưới 2 cột — mỗi thẻ bữa rộng
        // xấp xỉ trên điện thoại nên không bị kéo giãn.
        if (context.isDesktop) {
          // Cửa sổ hẹp (~1024px): cột trái thu lại, các bữa về 1 cột.
          final roomy = constraints.maxWidth - 64 - 400 - 28 >= _kMealGridMinWidth;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: roomy ? 400 : 360,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          weekSelector,
                          const SizedBox(height: 20),
                          summaryCard,
                          const SizedBox(height: 16),
                          dayBound(
                              _SuggestionCard(selectedDate: state.selectedDate)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bữa ăn trong ngày', style: _StS.sectionTitle),
                          const SizedBox(height: 12),
                          dayBound(_MealTimeline(
                            meals: state.dayData.meals,
                            selectedDate: state.selectedDate,
                            onAddItem: _openAddItemSheet,
                            onEditItem: _openEditItemSheet,
                            columns: roomy ? 2 : 1,
                          )),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        // Màn rộng vừa (tablet): 2 cột — tổng quan trái | timeline phải.
        if (constraints.maxWidth >= kWideContentWidth) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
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
                    ],
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(flex: 5, child: timeline),
              ],
            ),
          );
        }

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
      },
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
              child: Text('Thử lại', style: _StS.button),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── 1. Header ────────────────────────────────────────────────────────────────

class _HeaderRow extends StatelessWidget {
  final DateTime date;

  /// Thay cho nhãn ngày (dùng ở chế độ Tháng).
  final String? title;
  final _ViewMode viewMode;
  final ValueChanged<_ViewMode> onViewModeChanged;

  const _HeaderRow({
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
            style: context.isDesktop ? _StS.headerLarge : _StS.header,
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
  final _ViewMode current;
  final ValueChanged<_ViewMode> onChanged;

  const _ViewToggle({required this.current, required this.onChanged});

  static const _options = [
    (_ViewMode.day, 'Ngày'),
    (_ViewMode.month, 'Tháng'),
  ];

  @override
  Widget build(BuildContext context) {
    // Neu segmented: rãnh lõm + thumb violet trượt. Cao 38 (spec 54 dành
    // cho form auth — quá lớn cho header này).
    return SizedBox(
      width: 132,
      child: NeuSegmented<_ViewMode>(
        options: _options,
        value: current,
        onChanged: onChanged,
        height: 38,
        main: true,
        thumbTone: NeuTones.violet,
        selectedStyle: _StS.toggleOn,
        unselectedStyle: _StS.toggleOff,
      ),
    );
  }
}

// ─── 2. Bộ chọn ngày trong tuần ──────────────────────────────────────────────

/// Làm mờ + khoá thao tác phần nội dung khi đang chờ dữ liệu ngày mới.
class _DaySwitchFade extends StatelessWidget {
  final bool switching;
  final Widget child;

  const _DaySwitchFade({required this.switching, required this.child});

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

/// Hàng 7 ngày: bấm chip để chọn ngày; vuốt ngang (cả kéo chuột trên web) để
/// sang tuần trước/sau; phím ←/→ đổi ngày, Shift+←/→ đổi tuần.
class _WeekDaySelector extends StatefulWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  /// Ngày bị khoá theo gói (Free chỉ xem N ngày gần nhất).
  final bool Function(DateTime day) isLocked;

  const _WeekDaySelector({
    required this.selectedDate,
    required this.onDateSelected,
    required this.isLocked,
  });

  @override
  State<_WeekDaySelector> createState() => _WeekDaySelectorState();
}

class _WeekDaySelectorState extends State<_WeekDaySelector> {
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
  void didUpdateWidget(covariant _WeekDaySelector old) {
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
                      color: const Color(0xFFB8B0C8))),
              const SizedBox(height: 4),
              const Icon(Icons.lock_rounded,
                  size: 16, color: Color(0xFFB8A3DB)),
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
                  : const Color(0xFF6B7280),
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
                      ? const Color(0xFF7C3AED)
                      : const Color(0xFF1F2937)),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 3. Card tóm tắt dinh dưỡng ngày ────────────────────────────────────────

class _DailySummaryCard extends StatelessWidget {
  final DailyNutrition summary;
  final NutritionTargets? targets;
  final TextEditingController weightController;
  final bool savingWeight;
  final ValueChanged<String> onWeightSubmitted;

  const _DailySummaryCard({
    required this.summary,
    required this.targets,
    required this.weightController,
    required this.savingWeight,
    required this.onWeightSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final target = targets?.calories;
    final ring = _CalorieRing(eaten: summary.calories, target: target);
    final macros = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MacroBar(
          label: 'Đạm',
          value: summary.proteinG,
          target: targets?.proteinG,
          color: const Color(0xFF8B5CF6),
        ),
        const SizedBox(height: 12),
        _MacroBar(
          label: 'Tinh bột',
          value: summary.carbsG,
          target: targets?.carbsG,
          color: const Color(0xFF22C55E),
        ),
        const SizedBox(height: 12),
        _MacroBar(
          label: 'Chất béo',
          value: summary.fatG,
          target: targets?.fatG,
          color: const Color(0xFFF59E0B),
        ),
      ],
    );
    return NeuCard(
      raised: true,
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Dinh dưỡng trong ngày',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF4B5563),
                ),
              ),
              if (target != null)
                Text(
                  'Đã ăn ${_fmtThousands(summary.calories)} / ${_fmtThousands(target)} kcal',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF6B7280),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, box) {
              // Cột thanh macro cạnh vòng tròn cần ~135px (ở cỡ chữ chuẩn) để
              // "Tinh bột" + "160/348g" không bị cắt. Màn hẹp hoặc cỡ chữ hệ
              // thống lớn → xếp dọc: vòng ở trên, thanh rộng hết thẻ.
              final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
              final barWidth = box.maxWidth - _CalorieRing._size - 18;
              if (barWidth / scale < 135) {
                return Column(
                  children: [
                    ring,
                    const SizedBox(height: 18),
                    macros,
                  ],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: 18),
                  Expanded(child: macros),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFE2D9F0)),
          const SizedBox(height: 12),
          _WeightRow(
            controller: weightController,
            saving: savingWeight,
            onSubmitted: onWeightSubmitted,
          ),
        ],
      ),
    );
  }
}

/// 1.280 → "1.280" (dấu chấm ngăn nghìn kiểu VN).
String _fmtThousands(double v) {
  final digits = v.round().abs().toString();
  final buf = StringBuffer(v.round() < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Vòng tròn calo: cung tô dần theo đã ăn / mục tiêu, giữa vòng là số CÒN LẠI
/// (thứ người dùng cần biết để quyết định bữa tiếp theo). Màu theo trạng thái
/// — cùng ngưỡng với lịch tháng: <85% đang thiếu, 85–110% đạt, >110% vượt.
class _CalorieRing extends StatelessWidget {
  final double eaten;
  final double? target;

  const _CalorieRing({required this.eaten, required this.target});

  static const double _size = 124;

  @override
  Widget build(BuildContext context) {
    final t = target;
    final hasTarget = t != null && t > 0;
    final ratio = hasTarget ? eaten / t : 0.0;
    final over = ratio > 1.10;
    final onTarget = ratio >= 0.85 && !over;

    final List<Color> colors = over
        ? const [Color(0xFFFB7185), Color(0xFFE11D48)]
        : onTarget
            ? const [Color(0xFF34D399), Color(0xFF16A34A)]
            : const [Color(0xFFA78BFA), Color(0xFF7C3AED)];

    final String caption;
    final double number;
    if (!hasTarget) {
      caption = 'Đã ăn';
      number = eaten;
    } else if (eaten > t) {
      caption = 'Vượt';
      number = eaten - t;
    } else {
      caption = 'Còn lại';
      number = t - eaten;
    }

    return Semantics(
      label: hasTarget
          ? 'Đã ăn ${eaten.round()} trên ${t.round()} kilocalo, '
              '${caption.toLowerCase()} ${number.round()}'
          : 'Đã ăn ${eaten.round()} kilocalo',
      excludeSemantics: true,
      child: SizedBox(
        width: _size,
        height: _size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(progress: value, colors: colors),
            child: child,
          ),
          child: Padding(
            // Chữ nằm gọn trong lòng vòng dù cỡ chữ hệ thống lớn.
            padding: const EdgeInsets.all(22),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    caption,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                  Text(
                    _fmtThousands(number),
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: over
                          ? const Color(0xFFBE123C)
                          : const Color(0xFF1F2937),
                    ),
                  ),
                  Text(
                    'kcal',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final List<Color> colors;

  const _RingPainter({required this.progress, required this.colors});

  static const double _stroke = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    const start = -1.5707963267948966; // 12 giờ
    const full = 6.283185307179586;
    canvas.drawArc(
      rect,
      0,
      full,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..color = const Color(0xFFE2D9F0),
    );
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      start,
      full * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.colors != colors;
}

/// Một chất đa lượng: nhãn + "đã ăn/mục tiêu" trên một hàng, thanh tiến độ
/// bên dưới — đủ rộng nên số không bị xuống dòng như bố cục 3 cột cũ.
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
    final hasTarget = t != null && t > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF4B5563),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              hasTarget
                  ? '${value.toStringAsFixed(0)}/${t.toStringAsFixed(0)}g'
                  : '${value.toStringAsFixed(0)}g',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1F2937),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: hasTarget ? (value / t).clamp(0.0, 1.0) : 0,
            minHeight: 7,
            backgroundColor: const Color(0xFFE2D9F0),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

/// Cân nặng của ngày đang xem: một hàng mảnh cuối thẻ (nhập 1 lần/ngày nên
/// không cần chiếm 1/3 thẻ như trước).
class _WeightRow extends StatelessWidget {
  final TextEditingController controller;
  final bool saving;
  final ValueChanged<String> onSubmitted;

  const _WeightRow({
    required this.controller,
    required this.saving,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.monitor_weight_outlined,
            size: 18, color: Color(0xFF6B7280)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Cân nặng',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF4B5563),
            ),
          ),
        ),
        SizedBox(
          width: 96,
          child: NeuTextField(
            hint: 'Nhập',
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: onSubmitted,
            main: true,
            height: 36,
            horizontalPadding: 8,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
            hintStyle: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFFB8BEC8),
            ),
            suffixIcon: saving
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: Color(0xFFA78BFA),
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'kg',
          style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF6B7280)),
        ),
      ],
    );
  }
}

// ─── 4. Nút Xem đề xuất ──────────────────────────────────────────────────────

/// PC: lời mời xem gợi ý dạng thẻ (lấp khoảng trống dưới thẻ tổng quan, có
/// câu giải thích thay vì một nút trơ trọi).
class _SuggestionCard extends StatelessWidget {
  final DateTime selectedDate;
  const _SuggestionCard({required this.selectedDate});

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 20, color: Color(0xFF7C3AED)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chưa biết ăn gì tiếp?', style: _StS.sectionTitle),
                    const SizedBox(height: 2),
                    Text(
                      'Snaf gợi ý món bù đúng phần calo và chất còn thiếu của ngày này.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF6B7280),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          NeuButton(
            onPressed: () => showSuggestionsSheet(context, date: selectedDate),
            tone: NeuTones.violetPink,
            height: 48,
            child: Text('Xem đề xuất', style: _StS.button),
          ),
        ],
      ),
    );
  }
}

class _SuggestionButton extends StatelessWidget {
  final DateTime selectedDate;
  const _SuggestionButton({required this.selectedDate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: NeuButton(
        onPressed: () => showSuggestionsSheet(context, date: selectedDate),
        tone: NeuTones.violetPink,
        width: 200,
        height: 48,
        child: Text('Xem đề xuất', style: _StS.button),
      ),
    );
  }
}

// ─── 5. Danh sách bữa ăn ─────────────────────────────────────────────────────
//
// Mỗi bữa là một thẻ rộng hết bề ngang (bỏ cột nhãn + đường timeline bên trái,
// vốn chiếm ~1/3 chiều ngang làm tên món bị cắt). Bữa chưa ghi thu lại 1 dòng.

class _MealTimeline extends StatelessWidget {
  final List<MealEntry> meals;
  final DateTime selectedDate;
  final Future<void> Function(MealEntry meal, DateTime date) onAddItem;
  final Future<void> Function(MealEntry meal, MealItem item, DateTime date)
      onEditItem;

  /// 1 = danh sách dọc (mobile); 2 = lưới 2 cột (PC), đọc theo hàng:
  /// sáng | trưa, tối | phụ.
  final int columns;

  const _MealTimeline({
    required this.meals,
    required this.selectedDate,
    required this.onAddItem,
    required this.onEditItem,
    this.columns = 1,
  });

  Widget _column(Iterable<MealEntry> items) {
    final list = items.toList();
    return Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          _MealCard(
            meal: list[i],
            selectedDate: selectedDate,
            onAddItem: onAddItem,
            onEditItem: onEditItem,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (columns == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _column([
              for (var i = 0; i < meals.length; i += 2) meals[i],
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _column([
              for (var i = 1; i < meals.length; i += 2) meals[i],
            ]),
          ),
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < meals.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _MealCard(
            meal: meals[i],
            selectedDate: selectedDate,
            onAddItem: onAddItem,
            onEditItem: onEditItem,
          ),
        ],
      ],
    );
  }
}

class _MealCard extends StatelessWidget {
  final MealEntry meal;
  final DateTime selectedDate;
  final Future<void> Function(MealEntry meal, DateTime date) onAddItem;
  final Future<void> Function(MealEntry meal, MealItem item, DateTime date)
      onEditItem;

  const _MealCard({
    required this.meal,
    required this.selectedDate,
    required this.onAddItem,
    required this.onEditItem,
  });

  static LinearGradient _gradient(MealType type) {
    return switch (type) {
      MealType.breakfast => _kBreakfastGradient,
      MealType.lunch => _kLunchGradient,
      MealType.dinner => _kDinnerGradient,
      MealType.snack => _kSnackGradient,
    };
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: _gradient(meal.type),
      ),
    );
    final name = Text(
      meal.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF1F2937),
      ),
    );
    final addButton = _AddItemButton(onTap: () => onAddItem(meal, selectedDate));

    // Bữa chưa ghi: 1 dòng, không hiện "0 kcal 0g 0g 0g".
    if (!meal.isFilled) {
      return NeuCard(
        radius: 18,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            dot,
            const SizedBox(width: 10),
            Expanded(child: name),
            const SizedBox(width: 8),
            addButton,
          ],
        ),
      );
    }

    return NeuCard(
      radius: 22,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hàng 1: tên bữa LUÔN đủ chỗ (Expanded) + điểm. Không đặt chung
          // hàng với ảnh/giờ: cỡ chữ lớn sẽ ép tên bữa co về 0 và người dùng
          // không biết đây là bữa nào.
          Row(
            children: [
              dot,
              const SizedBox(width: 8),
              Expanded(child: name),
              if (meal.score != null) ...[
                const SizedBox(width: 8),
                MealScoreBadge(
                  score: meal.score!,
                  onTap: () => showMealScoreSheet(
                    context,
                    title: 'Điểm ${meal.name.toLowerCase()}',
                    score: meal.score!,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Hàng 2: ảnh + tổng calo, giờ ăn, đạm/bột/béo.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (meal.imageUrl != null) ...[
                _MealPhoto(url: meal.imageUrl!),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      children: [
                        Text(
                          '${_fmtThousands(meal.calories)} kcal',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1F2937),
                          ),
                        ),
                        if (meal.time != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              'lúc ${_fmtTime(meal.time!)}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Đạm ${_fmtNum(meal.proteinG)}g · Bột ${_fmtNum(meal.carbsG)}g'
                      ' · Béo ${_fmtNum(meal.fatG)}g',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFE7E2F0)),
          const SizedBox(height: 4),
          for (final item in meal.items)
            _MealItemRow(
              item: item,
              onTap: () => onEditItem(meal, item, selectedDate),
            ),
          const SizedBox(height: 4),
          addButton,
        ],
      ),
    );
  }
}

/// Backend trả `HH:mm:ss` — timeline chỉ hiện `HH:mm`.
String _fmtTime(String raw) => raw.length > 5 ? raw.substring(0, 5) : raw;

/// Ảnh bữa ăn (URL ký tạm, query đổi mỗi lần tải) — cacheKey bỏ query để không tải lại ảnh cũ.
/// Chạm để xem toàn màn hình. Lỗi/hết hạn thì ẩn đi.
class _MealPhoto extends StatelessWidget {
  final String url;

  const _MealPhoto({required this.url});

  static const double _size = 64;

  String get _cacheKey => Uri.parse(url).replace(query: '').toString();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openFullScreen(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CachedNetworkImage(
          imageUrl: url,
          cacheKey: _cacheKey,
          height: _size,
          width: _size,
          // Giải mã ở cỡ hiển thị thay vì ảnh gốc (có ảnh cũ tới 12MP): GPU
          // không phải thu nhỏ ảnh lớn mỗi khung khi cuộn. Chỉ đặt chiều
          // ngang (×1.5 dư cho ảnh ngang khi cover) để giữ đúng tỉ lệ ảnh.
          memCacheWidth:
              (_size * MediaQuery.devicePixelRatioOf(context) * 1.5).round(),
          fit: BoxFit.cover,
          placeholder: (_, __) => Container(
            height: _size,
            width: _size,
            color: const Color(0xFFF3F4F6),
          ),
          errorWidget: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  void _openFullScreen(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: InteractiveViewer(
          child: Center(
            child: CachedNetworkImage(
              imageUrl: url,
              cacheKey: _cacheKey,
              fit: BoxFit.contain,
              errorWidget: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 48,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Món ăn trong bữa — chạm để sửa/xoá ──────────────────────────────────────

class _MealItemRow extends StatelessWidget {
  final MealItem item;
  final VoidCallback onTap;

  const _MealItemRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final qtyLabel = (item.quantity != null)
        ? '${_fmtNum(item.quantity!)}${item.unit != null ? ' ${item.unit}' : ''}'
        : null;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF374151),
                      ),
                    ),
                    if (qtyLabel != null)
                      Text(
                        qtyLabel,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF9CA3AF),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${item.calories.toStringAsFixed(0)} kcal',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: Color(0xFFB8BEC8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddItemButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddItemButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return NeuChip(
      onTap: onTap,
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.add_rounded, size: 15, color: Color(0xFF5826A8)),
          const SizedBox(width: 4),
          Text(
            'Thêm món',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF5826A8),
            ),
          ),
        ],
      ),
    );
  }
}
