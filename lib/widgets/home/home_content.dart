import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/home_summary.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../nutrition/suggestions_sheet.dart';
import 'home_achievements.dart';
import 'home_actions.dart';
import 'home_header.dart';
import 'home_hero.dart';
import 'home_logic.dart';
import 'home_quality.dart';
import 'home_missions.dart';
import 'home_quick_add.dart';
import 'home_style.dart';
import 'home_trackers.dart';

// ─── Nội dung ─────────────────────────────────────────────────────────────────

class HomeContent extends ConsumerWidget {
  final HomeSummary summary;

  const HomeContent({super.key, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fullName = ref.watch(profileNotifierProvider).valueOrNull?.fullName;
    final todayDay = ref.watch(homeTodayDayProvider).valueOrNull;
    final dayMapAsync = ref.watch(homeDayMapProvider);
    final dayMap = dayMapAsync.valueOrNull ?? const {};
    final monthsLoading = !dayMapAsync.hasValue && !dayMapAsync.hasError;
    final now = DateTime.now();
    final insight = summary.insight;
    void openStats() => context.go(AppRoutes.mainStats);

    // Chỉ Chủ nhật / Thứ Hai và đủ dữ liệu.
    final weekly = !monthsLoading && isWeeklySummaryDay(now)
        ? weeklySummary(now, dayMap, summary.today.targets?.calories)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeGreeting(
            fullName: fullName,
            sub: contextualGreeting(now.hour, summary.today, summary.streak),
          ),
          kHomeGap,
          HomeHeroCard(today: summary.today, onOpen: openStats),
          kHomeGap,
          HomeActionsCard(
            today: summary.today,
            meals: todayDay?.meals,
            // push giữ shell sống bên dưới — xem MainShell._onNavTap.
            onCamera: () => context.push(
              '${AppRoutes.mainCamera}?from=${AppRoutes.mainHome}',
            ),
            onSuggest: () => showSuggestionsSheet(context, date: DateTime.now()),
            onOpenStats: openStats,
          ),
          kHomeGap,
          // Tự kèm khoảng cách dưới; ẩn hẳn khi backend chưa có endpoint.
          HomeQuickAddCard(today: summary.today),
          HomeQualityCard(
            quality: dayQuality(todayDay?.meals),
            onOpen: openStats,
          ),
          kHomeGap,
          HomeMissionsCard(missions: summary.missions, points: summary.points),
          if (insight != null) ...[
            kHomeGap,
            HomeInsightCard(insight: insight),
          ],
          kHomeGap,
          HomeStreakWeekCard(
            streak: summary.streak,
            dots: weekDots(now, dayMap, summary.streak.loggedToday),
          ),
          kHomeGap,
          HomeWeightCard(
            points: weightSeries(now, dayMap, todayDay?.weightKg),
            loading: monthsLoading,
            weightLogged: summary.today.weightLogged,
          ),
          if (weekly != null) ...[
            kHomeGap,
            HomeWeeklySummaryCard(data: weekly, onOpen: openStats),
          ],
          kHomeGap,
          HomeAchievements(items: summary.achievements),
        ],
      ),
    );
  }
}

