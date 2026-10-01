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
import '../../utils/responsive.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/meal_item_form_sheet.dart';
import '../../widgets/nutrition/meal_score_card.dart';
import '../../widgets/nutrition/suggestions_sheet.dart';
import '../../widgets/app_toast.dart';

// Static TextStyle cache cho các phần neu (heading/nút/chip = Baloo 2).
class _StS {
  static final header = GoogleFonts.baloo2(
    fontSize: 19, fontWeight: FontWeight.w700, color: const Color(0xFF1F2937),
  );
  // Chữ trên nền neu tím nhạt dùng onColor (tím đậm) — chữ trắng gần như
  // không đọc được trên nền pastel.
  static final toggleOn = GoogleFonts.baloo2(
    fontSize: 13, fontWeight: FontWeight.w700, color: NeuTones.violet.onColor,
  );
  static final toggleOff = GoogleFonts.baloo2(
    fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF9CA3AF),
  );
  static final button = GoogleFonts.baloo2(
    fontSize: 16, fontWeight: FontWeight.w700, color: NeuTones.violetPink.onColor,
  );
}

// ─── Màu pastel cục bộ cho màn nutrition tracking ────────────────────────────
// Giữ riêng ở đây — không import từ nutrition_result_screen (private) để tránh
// tạo coupling; nhân bản vài hằng là ổn hơn là export file-private consts.

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

// Gradient cho label tab bữa ăn trong timeline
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

// Chip ngày chưa chọn — lavender nhạt F3E8FF = NeuTones.dayChip.base
const _kTimelineLineColor = Color(0xFFE9D5FF);
const _kTimelineNodeColor = Color(0xFFA78BFA);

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

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  _ViewMode _viewMode = _ViewMode.day;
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

  Future<void> _openAddItemSheet(MealEntry meal, DateTime selectedDate) {
    return showMealItemFormSheet(context, meal: meal, selectedDate: selectedDate);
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
      viewMode: _viewMode,
      onViewModeChanged: (mode) => setState(() => _viewMode = mode),
    );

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
        // Màn rộng (web/desktop): 2 cột — tổng quan trái | timeline phải.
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
            const Icon(Icons.cloud_off_rounded, size: 40, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: const Color(0xFF6B7280), fontSize: 14),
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
  final _ViewMode viewMode;
  final ValueChanged<_ViewMode> onViewModeChanged;

  const _HeaderRow({
    required this.date,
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
            '$weekdayLabel, $dateLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _StS.header,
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
                position: Tween(begin: begin, end: Offset.zero).animate(animation),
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
                      fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFFB8B0C8))),
              const SizedBox(height: 4),
              const Icon(Icons.lock_rounded, size: 16, color: Color(0xFFB8A3DB)),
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
    // Neu card lớn r28, giữ gradient gốc. Padding giữ 18 (spec 20) để
    // hàng 3 cột không chật ở màn 360w.
    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tổng calo & dinh dưỡng trong ngày',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Trái: thẻ trắng calo
              Expanded(
                flex: 3,
                child: _CalorieCard(
                  calories: summary.calories,
                  targetCalories: targets?.calories,
                ),
              ),
              const SizedBox(width: 10),
              // Giữa: 3 chỉ số macro
              Expanded(
                flex: 4,
                child: _MacroColumn(summary: summary, targets: targets),
              ),
              const SizedBox(width: 10),
              // Phải: cân nặng
              Expanded(
                flex: 3,
                child: _WeightSection(
                  controller: weightController,
                  saving: savingWeight,
                  onSubmitted: onWeightSubmitted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalorieCard extends StatelessWidget {
  final double calories;
  final double? targetCalories;

  const _CalorieCard({required this.calories, this.targetCalories});

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          // Vòng tròn gradient tím với bolt
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: _kPurpleGradient,
            ),
            child: const Icon(Icons.bolt, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 8),
          // Số calo
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: calories.toStringAsFixed(0),
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                TextSpan(
                  text: targetCalories != null
                      ? ' / ${targetCalories!.toStringAsFixed(0)}'
                      : '\nkcal',
                  style: GoogleFonts.inter(
                    fontSize: targetCalories != null ? 12 : 10,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            targetCalories != null ? 'kcal · Calo' : 'Calo',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroColumn extends StatelessWidget {
  final DailyNutrition summary;
  final NutritionTargets? targets;

  const _MacroColumn({required this.summary, this.targets});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _MacroRow(
          icon: Icons.water_drop_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFFFCD34D), Color(0xFFFBBF24)],
          ),
          value: summary.fatG,
          target: targets?.fatG,
          label: 'Chất béo',
        ),
        const SizedBox(height: 10),
        _MacroRow(
          icon: Icons.grain_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF34D399), Color(0xFF22C55E)],
          ),
          value: summary.carbsG,
          target: targets?.carbsG,
          label: 'Tinh bột',
        ),
        const SizedBox(height: 10),
        _MacroRow(
          icon: Icons.fitness_center_rounded,
          gradient: _kPurpleGradient,
          value: summary.proteinG,
          target: targets?.proteinG,
          label: 'Protein',
        ),
      ],
    );
  }
}

class _MacroRow extends StatelessWidget {
  final IconData icon;
  final LinearGradient gradient;
  final double value;
  final double? target;
  final String label;

  const _MacroRow({
    required this.icon,
    required this.gradient,
    required this.value,
    required this.label,
    this.target,
  });

  @override
  Widget build(BuildContext context) {
    final valueText = target != null
        ? '${value.toStringAsFixed(0)}/${target!.toStringAsFixed(0)}g'
        : '${value.toStringAsFixed(0)}g';
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
          child: Icon(icon, color: Colors.white, size: 14),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                valueText,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F2937),
                ),
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeightSection extends StatelessWidget {
  final TextEditingController controller;
  final bool saving;
  final ValueChanged<String> onSubmitted;

  const _WeightSection({
    required this.controller,
    required this.saving,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cân nặng',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 6),
          // Neu input lõm (viền focus = BoxShadow ôm pill).
          NeuTextField(
            hint: 'Nhập',
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: onSubmitted,
            main: true,
            height: 34,
            horizontalPadding: 8,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
            hintStyle: GoogleFonts.inter(
              fontSize: 11,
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
                : Text(
                    'kg',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ─── 4. Nút Xem đề xuất ──────────────────────────────────────────────────────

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

// ─── 5. Timeline bữa ăn ──────────────────────────────────────────────────────
//
// Cấu trúc: thay vì IntrinsicHeight (không tương thích với Wrap trong pill),
// mỗi bữa render là một Row độc lập. Đường kẻ nối giữa các bữa được render
// như một widget riêng (_TimelineConnector) nằm giữa các Row.
// Điều này tránh hoàn toàn việc query intrinsic height trên Wrap.

class _MealTimeline extends StatelessWidget {
  final List<MealEntry> meals;
  final DateTime selectedDate;
  final Future<void> Function(MealEntry meal, DateTime date) onAddItem;
  final Future<void> Function(MealEntry meal, MealItem item, DateTime date)
      onEditItem;

  const _MealTimeline({
    required this.meals,
    required this.selectedDate,
    required this.onAddItem,
    required this.onEditItem,
  });

  static LinearGradient _labelGradient(MealType type) {
    return switch (type) {
      MealType.breakfast => _kBreakfastGradient,
      MealType.lunch => _kLunchGradient,
      MealType.dinner => _kDinnerGradient,
      MealType.snack => _kSnackGradient,
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (int i = 0; i < meals.length; i++) {
      items.add(
        _MealTimelineRow(
          meal: meals[i],
          labelGradient: _labelGradient(meals[i].type),
          selectedDate: selectedDate,
          onAddItem: onAddItem,
          onEditItem: onEditItem,
        ),
      );
      // Đường kẻ nối giữa các bữa (không thêm sau bữa cuối)
      if (i < meals.length - 1) {
        items.add(const _TimelineConnector());
      }
    }
    return Column(children: items);
  }
}

/// Đường kẻ dọc nối 2 node timeline liền kề.
/// Căn thẳng với tâm nút tròn: 78px (label) + 10px (gap) + 6px (bán kính node).
class _TimelineConnector extends StatelessWidget {
  const _TimelineConnector();

  static const double _labelWidth = 78;
  static const double _gapWidth = 10;
  static const double _nodeWidth = 12;
  static const double _connectorHeight = 28;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: _labelWidth + _gapWidth),
        SizedBox(
          width: _nodeWidth,
          child: Center(
            child: Container(
              width: 2,
              height: _connectorHeight,
              color: _kTimelineLineColor,
            ),
          ),
        ),
        const Expanded(child: SizedBox()),
      ],
    );
  }
}

class _MealTimelineRow extends StatelessWidget {
  final MealEntry meal;
  final LinearGradient labelGradient;
  final DateTime selectedDate;
  final Future<void> Function(MealEntry meal, DateTime date) onAddItem;
  final Future<void> Function(MealEntry meal, MealItem item, DateTime date)
      onEditItem;

  const _MealTimelineRow({
    required this.meal,
    required this.labelGradient,
    required this.selectedDate,
    required this.onAddItem,
    required this.onEditItem,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cột trái: label tab bữa ăn
        _MealLabelTab(name: meal.name, gradient: labelGradient),
        const SizedBox(width: 10),

        // Nút tròn timeline
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: meal.isFilled ? _kTimelineNodeColor : Colors.white,
              border: Border.all(color: _kTimelineNodeColor, width: 2),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Cột phải: giờ + pill dinh dưỡng + danh sách món + nút thêm
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (meal.time != null || meal.score != null) ...[
                Row(
                  children: [
                    if (meal.time != null)
                      Text(
                        _fmtTime(meal.time!),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF9CA3AF),
                        ),
                      ),
                    const Spacer(),
                    if (meal.score != null)
                      MealScoreBadge(
                        score: meal.score!,
                        onTap: () => showMealScoreSheet(
                          context,
                          title: 'Điểm ${meal.name.toLowerCase()}',
                          score: meal.score!,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              _NutritionPill(meal: meal),
              if (meal.imageUrl != null) ...[
                const SizedBox(height: 8),
                _MealPhoto(url: meal.imageUrl!),
              ],
              if (meal.items.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...meal.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _MealItemRow(
                      item: item,
                      onTap: () => onEditItem(meal, item, selectedDate),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              _AddItemButton(onTap: () => onAddItem(meal, selectedDate)),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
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
          height: 120,
          width: double.infinity,
          fit: BoxFit.cover,
          placeholder: (_, __) => Container(
            height: 120,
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

class _MealLabelTab extends StatelessWidget {
  final String name;
  final LinearGradient gradient;

  const _MealLabelTab({required this.name, required this.gradient});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }
}

class _NutritionPill extends StatelessWidget {
  final MealEntry meal;

  const _NutritionPill({required this.meal});

  @override
  Widget build(BuildContext context) {
    final kcalStr = meal.isFilled
        ? '${meal.calories.toStringAsFixed(0)} kcal'
        : '0 kcal';
    final fatStr = meal.isFilled ? '${_fmtNum(meal.fatG)}g' : '0g';
    final carbsStr = meal.isFilled ? '${_fmtNum(meal.carbsG)}g' : '0g';
    final proteinStr = meal.isFilled ? '${_fmtNum(meal.proteinG)}g' : '0g';

    // Pill neu M: thân trắng + lớp đáy lavender thay cho viền.
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          _PillChip(
            dotColor: const Color(0xFFF59E0B),
            text: kcalStr,
          ),
          _PillChip(
            dotColor: const Color(0xFF38BDF8),
            text: fatStr,
          ),
          _PillChip(
            dotColor: const Color(0xFF34D399),
            text: carbsStr,
          ),
          _PillChip(
            dotColor: const Color(0xFFA78BFA),
            text: proteinStr,
          ),
        ],
      ),
    );
  }
}

class _PillChip extends StatelessWidget {
  final Color dotColor;
  final String text;

  const _PillChip({required this.dotColor, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: dotColor,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF374151),
          ),
        ),
      ],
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
        ? ' · ${_fmtNum(item.quantity!)}${item.unit != null ? ' ${item.unit}' : ''}'
        : '';
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${item.name}$qtyLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF374151),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${item.calories.toStringAsFixed(0)} kcal',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFFB8BEC8)),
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
