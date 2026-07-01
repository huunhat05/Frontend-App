import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/daily_nutrition.dart';
import '../../data/models/meal_entry.dart';
import '../../providers/nutrition_provider.dart';

// ─── Màu pastel cục bộ cho màn nutrition tracking ────────────────────────────
// Giữ riêng ở đây — không import từ nutrition_result_screen (private) để tránh
// tạo coupling; nhân bản vài hằng là ổn hơn là export file-private consts.

const _kCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE9D5FF), Color(0xFFFBCFE8)],
);

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

const _kButtonGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFFA78BFA), Color(0xFFF0ABFC)],
);

// Chip ngày được chọn — tím đậm hơn một chút
const _kDaySelectedGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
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

// Chip ngày chưa chọn — lavender nhạt
const _kDayChipColor = Color(0xFFF3E8FF);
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

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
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
          error: (e, _) => Center(
            child: Text(
              'Không tải được dữ liệu.\n$e',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: Colors.red, fontSize: 14),
            ),
          ),
          data: (state) => _buildContent(state),
        ),
      ),
    );
  }

  Widget _buildContent(NutritionDayState state) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: ngày + toggle Ngày/Tháng
          _HeaderRow(
            date: state.selectedDate,
            viewMode: _viewMode,
            onViewModeChanged: (mode) => setState(() => _viewMode = mode),
          ),
          const SizedBox(height: 16),

          // 2. Bộ chọn ngày trong tuần
          _WeekDaySelector(
            selectedDate: state.selectedDate,
            onDateSelected: (date) {
              ref.read(nutritionDayNotifierProvider.notifier).selectDate(date);
            },
          ),
          const SizedBox(height: 20),

          // 3. Card tóm tắt dinh dưỡng ngày
          _DailySummaryCard(
            summary: state.dayData.summary,
            weightController: _weightController,
          ),
          const SizedBox(height: 16),

          // 4. Nút "Xem đề xuất"
          const _SuggestionButton(),
          const SizedBox(height: 28),

          // 5. Timeline bữa ăn
          _MealTimeline(meals: state.dayData.meals),
        ],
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
        Text(
          '$weekdayLabel, $dateLabel',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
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

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleSegment(
            label: 'Ngày',
            selected: current == _ViewMode.day,
            onTap: () => onChanged(_ViewMode.day),
          ),
          _ToggleSegment(
            label: 'Tháng',
            selected: current == _ViewMode.month,
            onTap: () => onChanged(_ViewMode.month),
          ),
        ],
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToggleSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFFA78BFA).withValues(alpha: 0.18),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected
                ? const Color(0xFF7C3AED)
                : const Color(0xFF9CA3AF),
          ),
        ),
      ),
    );
  }
}

// ─── 2. Bộ chọn ngày trong tuần ──────────────────────────────────────────────

class _WeekDaySelector extends StatelessWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  const _WeekDaySelector({
    required this.selectedDate,
    required this.onDateSelected,
  });

  /// Lấy 7 ngày của tuần chứa [date] (bắt đầu từ Thứ Hai).
  static List<DateTime> _weekDays(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  @override
  Widget build(BuildContext context) {
    final days = _weekDays(selectedDate);
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);
    final selectedNorm = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((day) {
        final dayNorm = DateTime(day.year, day.month, day.day);
        final isSelected = dayNorm == selectedNorm;
        final isToday = dayNorm == todayNorm;
        return _DayChip(
          day: day,
          isSelected: isSelected,
          isToday: isToday,
          onTap: () => onDateSelected(day),
        );
      }).toList(),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  const _DayChip({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final weekdayAbbr = _kChipWeekday[day.weekday] ?? '';
    final dayNum = day.day.toString();

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 40,
        height: 58,
        decoration: BoxDecoration(
          gradient: isSelected ? _kDaySelectedGradient : null,
          color: isSelected ? null : _kDayChipColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              weekdayAbbr,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? Colors.white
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
                    ? Colors.white
                    : (isToday
                        ? const Color(0xFF7C3AED)
                        : const Color(0xFF1F2937)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── 3. Card tóm tắt dinh dưỡng ngày ────────────────────────────────────────

class _DailySummaryCard extends StatelessWidget {
  final DailyNutrition summary;
  final TextEditingController weightController;

  const _DailySummaryCard({
    required this.summary,
    required this.weightController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: _kCardGradient,
        borderRadius: BorderRadius.circular(24),
      ),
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
                child: _CalorieCard(calories: summary.calories),
              ),
              const SizedBox(width: 10),
              // Giữa: 3 chỉ số macro
              Expanded(
                flex: 4,
                child: _MacroColumn(summary: summary),
              ),
              const SizedBox(width: 10),
              // Phải: cân nặng
              Expanded(
                flex: 3,
                child: _WeightSection(controller: weightController),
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

  const _CalorieCard({required this.calories});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFA78BFA).withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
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
                  text: '\nkcal',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Calo',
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

  const _MacroColumn({required this.summary});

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
          value: '${summary.fatG}g',
          label: 'Chất béo',
        ),
        const SizedBox(height: 10),
        _MacroRow(
          icon: Icons.grain_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF34D399), Color(0xFF22C55E)],
          ),
          value: '${summary.carbsG}g',
          label: 'Tinh bột',
        ),
        const SizedBox(height: 10),
        _MacroRow(
          icon: Icons.fitness_center_rounded,
          gradient: _kPurpleGradient,
          value: '${summary.proteinG}g',
          label: 'Protein',
        ),
      ],
    );
  }
}

class _MacroRow extends StatelessWidget {
  final IconData icon;
  final LinearGradient gradient;
  final String value;
  final String label;

  const _MacroRow({
    required this.icon,
    required this.gradient,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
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
                value,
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

  const _WeightSection({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFA78BFA).withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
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
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
            decoration: InputDecoration(
              hintText: 'Cập nhật',
              hintStyle: GoogleFonts.inter(
                fontSize: 11,
                color: const Color(0xFFD1D5DB),
              ),
              suffixText: 'kg',
              suffixStyle: GoogleFonts.inter(
                fontSize: 11,
                color: const Color(0xFF9CA3AF),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE9D5FF)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: Color(0xFFA78BFA),
                  width: 1.5,
                ),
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
  const _SuggestionButton();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: () {
          // TODO: navigate to suggestions screen khi backend sẵn sàng
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          decoration: BoxDecoration(
            gradient: _kButtonGradient,
            borderRadius: BorderRadius.circular(50),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFA78BFA).withValues(alpha: 0.30),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            'Xem đề xuất',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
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

  const _MealTimeline({required this.meals});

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

  const _MealTimelineRow({
    required this.meal,
    required this.labelGradient,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Cột trái: label tab bữa ăn
        _MealLabelTab(name: meal.name, gradient: labelGradient),
        const SizedBox(width: 10),

        // Nút tròn timeline
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: meal.isFilled ? _kTimelineNodeColor : Colors.white,
            border: Border.all(color: _kTimelineNodeColor, width: 2),
          ),
        ),
        const SizedBox(width: 12),

        // Cột phải: giờ + pill dinh dưỡng
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (meal.time != null) ...[
                Text(
                  meal.time!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              _NutritionPill(meal: meal),
            ],
          ),
        ),
      ],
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
        : '000 kcal';
    final fatStr = meal.isFilled ? '${meal.fatG}g' : '0g';
    final carbsStr = meal.isFilled ? '${meal.carbsG}g' : '0g';
    final proteinStr = meal.isFilled ? '${meal.proteinG}g' : '0g';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE9D5FF),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFA78BFA).withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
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
