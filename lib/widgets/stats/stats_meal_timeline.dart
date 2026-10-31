import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/meal_entry.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import '../nutrition/meal_score_card.dart';
import '../nutrition/suggestions_sheet.dart';
import 'stats_common.dart';

// Màu chấm nhận diện từng bữa trong thẻ bữa ăn
const _kBreakfastGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.cyan300, AppColors.sky400],
);
const _kLunchGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.amber200, AppColors.amber400],
);
const _kDinnerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.rose300, AppColors.pink400],
);
const _kSnackGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.emerald300, AppColors.emerald400],
);

// ─── 4. Nút Xem đề xuất ──────────────────────────────────────────────────────

class StatsSuggestionButton extends StatelessWidget {
  final DateTime selectedDate;
  const StatsSuggestionButton({super.key, required this.selectedDate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: NeuButton(
        onPressed: () => showSuggestionsSheet(context, date: selectedDate),
        tone: NeuTones.violetPink,
        width: 200,
        height: 48,
        child: Text('Xem đề xuất', style: StatsText.button),
      ),
    );
  }
}

// ─── 5. Danh sách bữa ăn ─────────────────────────────────────────────────────
//
// Mỗi bữa là một thẻ rộng hết bề ngang (bỏ cột nhãn + đường timeline bên trái,
// vốn chiếm ~1/3 chiều ngang làm tên món bị cắt). Bữa chưa ghi thu lại 1 dòng.

class StatsMealTimeline extends StatelessWidget {
  final List<MealEntry> meals;
  final DateTime selectedDate;
  final Future<void> Function(MealEntry meal, DateTime date) onAddItem;
  final Future<void> Function(MealEntry meal, MealItem item, DateTime date)
      onEditItem;

  const StatsMealTimeline({
    super.key,
    required this.meals,
    required this.selectedDate,
    required this.onAddItem,
    required this.onEditItem,
  });

  @override
  Widget build(BuildContext context) {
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
        color: AppColors.ink,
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
                          '${statsFmtThousands(meal.calories)} kcal',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (meal.time != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              'lúc ${_fmtTime(meal.time!)}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textHint,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Đạm ${statsFmtNum(meal.proteinG)}g · Bột ${statsFmtNum(meal.carbsG)}g'
                      ' · Béo ${statsFmtNum(meal.fatG)}g',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.timelineDivider),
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
            color: AppColors.divider,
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
        ? '${statsFmtNum(item.quantity!)}${item.unit != null ? ' ${item.unit}' : ''}'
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
                        color: AppColors.inkSoft,
                      ),
                    ),
                    if (qtyLabel != null)
                      Text(
                        qtyLabel,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: AppColors.textHint,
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
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: AppColors.inputHint),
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
          const Icon(Icons.add_rounded, size: 15, color: AppColors.violetInk),
          const SizedBox(width: 4),
          Text(
            'Thêm món',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.violetInk,
            ),
          ),
        ],
      ),
    );
  }
}
