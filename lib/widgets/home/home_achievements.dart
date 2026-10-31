import 'package:flutter/material.dart';

import '../../data/models/home_summary.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_style.dart';

// ─── Thành tích ───────────────────────────────────────────────────────────────

/// Rộng 104 để ở 375px lộ một phần ô thứ 4, gợi ý có thể cuộn ngang.
const _badgeW = 104.0;
const _badgeH = 144.0;

class HomeAchievements extends StatelessWidget {
  final List<HomeAchievement> items;

  const HomeAchievements({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final unlocked = items.where((a) => a.unlocked).length;
    // Đã mở khoá lên trước, còn lại xếp theo mức gần đạt nhất.
    final sorted = [...items]..sort((a, b) {
        if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
        final ra = a.target == 0 ? 0.0 : a.progress / a.target;
        final rb = b.target == 0 ? 0.0 : b.progress / b.target;
        return rb.compareTo(ra);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Thành tích', style: HS.cardTitle)),
            Text('$unlocked/${items.length} huy hiệu', style: HS.label),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _badgeH + 12,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: sorted.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _BadgeTile(item: sorted[i]),
          ),
        ),
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  final HomeAchievement item;

  const _BadgeTile({required this.item});

  static const _icons = {
    'FIRST_LOG': Icons.flag_rounded,
    'STREAK_3': Icons.local_fire_department_rounded,
    'STREAK_7': Icons.whatshot_rounded,
    'STREAK_30': Icons.military_tech_rounded,
    'MEALS_30': Icons.restaurant_rounded,
    'MEALS_100': Icons.ramen_dining_rounded,
    'TARGET_7': Icons.track_changes_rounded,
    'WEIGHT_5': Icons.monitor_weight_rounded,
    'POINTS_1000': Icons.emoji_events_rounded,
  };

  static const _gradients = {
    'STREAK_3': [AppColors.orange300, AppColors.orange500],
    'STREAK_7': [AppColors.orange400, AppColors.error],
    'STREAK_30': [AppColors.amber400, AppColors.amber600],
    'TARGET_7': [AppColors.emerald300, AppColors.success],
    'WEIGHT_5': [AppColors.cyan300, AppColors.sky400],
    'POINTS_1000': [AppColors.amber200, AppColors.warning],
  };

  @override
  Widget build(BuildContext context) {
    final a = item;
    final colors =
        _gradients[a.code] ?? const [AppColors.violet400, AppColors.indigo400];
    final ratio = a.target == 0 ? 0.0 : a.progress / a.target;

    return Tooltip(
      message: a.description,
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: '${a.title}. ${a.description} '
            '${a.unlocked ? 'Đã đạt' : '${a.progress}/${a.target}'}',
        excludeSemantics: true,
        child: NeuCard(
          width: _badgeW,
          radius: 24,
          depth: NeuDepth.m,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: a.unlocked
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: colors,
                            )
                          : null,
                      color: a.unlocked ? null : AppColors.lockedFill,
                      border: a.unlocked
                          ? null
                          : Border.all(color: AppColors.lockedBorder, width: 1.5),
                      boxShadow: a.unlocked
                          ? [
                              BoxShadow(
                                color: colors.last.withValues(alpha: 0.35),
                                offset: const Offset(0, 4),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      _icons[a.code] ?? Icons.star_rounded,
                      size: 24,
                      color: a.unlocked ? Colors.white : AppColors.lockedText,
                    ),
                  ),
                  // Ổ khoá nhỏ ở góc: huy hiệu chưa mở trông "đang chờ" thay
                  // vì bị vô hiệu hoá.
                  if (!a.unlocked)
                    Positioned(
                      right: -4,
                      bottom: -2,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.inkA18,
                              offset: Offset(0, 1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.lock_rounded,
                            size: 12, color: kMuted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  a.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: a.unlocked
                      ? HS.badgeTitle
                      : HS.badgeTitle.copyWith(color: kMuted),
                ),
              ),
              if (a.unlocked)
                Text(
                  'Đã đạt',
                  style: HS.small.copyWith(
                    color: AppColors.emerald600,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else ...[
                HomeBar(ratio: ratio, height: 5, color: AppColors.violet400),
                const SizedBox(height: 4),
                Text('${a.progress}/${a.target}', style: HS.small),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

