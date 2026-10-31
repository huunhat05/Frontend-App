import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models/home_summary.dart';
import '../../data/models/meal_entry.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_logic.dart';
import 'home_style.dart';

// Thẻ hành động chính ngay dưới hero: "bữa tiếp theo" (kèm gợi ý calo) + dòng
// thời gian 4 bữa hôm nay + nút "Chụp bữa ăn" / "Gợi ý món". Chung một thẻ để
// trang không nói một việc hai lần.

const _thumbH = 56.0;

class _SlotData {
  final MealType type;
  final bool logged;
  final double? kcal;
  final String? imageUrl;
  const _SlotData(this.type, this.logged, this.kcal, this.imageUrl);
}

/// Gộp loggedMealTypes (có ngay từ /home) + chi tiết từng bữa từ /nutrition
/// (ảnh, kcal) khi đã tải.
List<_SlotData> _buildSlots(HomeToday today, List<MealEntry>? meals) {
  return [
    for (final type in MealType.values)
      () {
        final entries = (meals ?? const <MealEntry>[])
            .where((m) => m.type == type && m.isFilled)
            .toList();
        String? image;
        for (final m in entries) {
          if (m.imageUrl != null) {
            image = m.imageUrl;
            break;
          }
        }
        return _SlotData(
          type,
          today.loggedMealTypes.contains(type) || entries.isNotEmpty,
          entries.isEmpty ? null : entries.fold<double>(0, (s, m) => s + m.calories),
          image,
        );
      }(),
  ];
}

class HomeActionsCard extends StatelessWidget {
  final HomeToday today;
  final List<MealEntry>? meals;
  final VoidCallback onCamera;
  final VoidCallback onSuggest;
  final VoidCallback onOpenStats;

  const HomeActionsCard({
    super.key,
    required this.today,
    required this.meals,
    required this.onCamera,
    required this.onSuggest,
    required this.onOpenStats,
  });

  @override
  Widget build(BuildContext context) {
    final meal = nextMeal(today.loggedMealTypes, DateTime.now().hour);
    final color = meal == null ? AppColors.emerald600 : kMealColor[meal]!;
    final title = meal == null ? 'Đã ghi đủ 3 bữa chính' : kMealLabel[meal]!;
    final slots = _buildSlots(today, meals);

    return NeuCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    meal == null ? Icons.check_rounded : kMealIcon[meal],
                    size: 24,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meal == null ? 'HÔM NAY' : 'BỮA TIẾP THEO',
                          style: HS.eyebrow),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HS.cardTitle.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 2),
                      Text(mealGuidance(today, meal),
                          style: HS.body.copyWith(color: kSubtle)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Dòng thời gian hôm nay: đã ghi → ảnh + kcal (mở Thống kê);
          // chưa ghi → ô "+" mở camera.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < slots.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _MealSlot(
                    slot: slots[i],
                    isNext: slots[i].type == meal,
                    onTap: slots[i].logged ? onOpenStats : onCamera,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Semantics(
                  button: true,
                  label: meal == null
                      ? 'Chụp bữa ăn'
                      : 'Chụp bữa ăn — $title',
                  excludeSemantics: true,
                  child: _CameraButton(onTap: onCamera),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Gợi ý món',
                  excludeSemantics: true,
                  child: _SuggestButton(onTap: onSuggest),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MealSlot extends StatelessWidget {
  final _SlotData slot;
  final bool isNext;
  final VoidCallback onTap;

  const _MealSlot({
    required this.slot,
    required this.isNext,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = kMealColor[slot.type]!;
    final name = kMealLabel[slot.type]!;
    final kcal = slot.kcal;
    final caption = slot.logged
        ? (kcal != null ? '${fmtInt(kcal)} kcal' : 'Đã ghi')
        : 'Thêm';
    final image = slot.imageUrl;

    final Widget inner;
    if (!slot.logged) {
      inner = const Icon(Icons.add_rounded, size: 26, color: kViolet);
    } else if (image != null) {
      inner = CachedNetworkImage(
        imageUrl: image,
        // URL ký tạm đổi query mỗi lần tải — cache theo đường dẫn.
        cacheKey: Uri.parse(image).replace(query: '').toString(),
        height: _thumbH,
        width: double.infinity,
        memCacheHeight:
            (_thumbH * MediaQuery.devicePixelRatioOf(context) * 1.5).round(),
        fit: BoxFit.cover,
        placeholder: (_, __) => const SizedBox.shrink(),
        errorWidget: (_, __, ___) =>
            Icon(kMealIcon[slot.type], size: 26, color: color),
      );
    } else {
      inner = Icon(kMealIcon[slot.type], size: 26, color: color);
    }

    return Semantics(
      button: true,
      label: slot.logged
          ? '$name: đã ghi${kcal != null ? ', ${fmtInt(kcal)} kcal' : ''}. Xem trong thống kê'
          : '$name: chưa ghi. Chụp ${name.toLowerCase()}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Text(
              kMealShort[slot.type]!,
              style: HS.inter.copyWith(
                fontSize: 12,
                height: 1.2,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
                color: isNext ? kViolet : kSubtle,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              height: _thumbH,
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: slot.logged ? color.withValues(alpha: 0.12) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: slot.logged
                    ? null
                    : Border.all(
                        color: isNext
                            ? kViolet
                            : kViolet.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                boxShadow: isNext && !slot.logged
                    ? [
                        BoxShadow(
                          color: kViolet.withValues(alpha: 0.14),
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
              child: inner,
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: HS.inter.copyWith(
                fontSize: 12,
                height: 1.2,
                fontWeight: slot.logged ? FontWeight.w600 : FontWeight.w500,
                color: slot.logged ? kInk : kSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CameraButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: kViolet.withValues(alpha: 0.30),
            offset: const Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.photo_camera_rounded,
                    size: 24, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Chụp bữa ăn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HS.baloo.copyWith(fontSize: 17, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SuggestButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: kViolet.withValues(alpha: 0.35), width: 1.5),
    );
    return Material(
      color: Colors.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 20, color: kViolet),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Gợi ý món',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HS.baloo.copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
