import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/home_summary.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/brand/app_logo.dart';
import '../../widgets/home/home_actions.dart';
import '../../widgets/home/home_hero.dart';
import '../../widgets/home/home_logic.dart';
import '../../widgets/home/home_quality.dart';
import '../../widgets/home/home_quick_add.dart';
import '../../widgets/home/home_style.dart';
import '../../widgets/home/home_trackers.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/suggestions_sheet.dart';

// ─── Trang chủ ────────────────────────────────────────────────────────────────
// Thứ bậc: "hôm nay mình thế nào & làm gì tiếp" (hero calo + macro → bữa tiếp
// theo, dòng thời gian, chụp/gợi ý) → ghi nhanh món quen → chất lượng hôm nay
// → nhiệm vụ → nhận xét AI Coach → chuỗi tuần / cân nặng / tổng kết tuần →
// thành tích. Dữ liệu: GET /home + /nutrition (hôm nay) + /nutrition/month
// (tháng này & trước) + /meals/frequent.

const _gap = SizedBox(height: 24);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) {
    ref.invalidate(homeDayMapProvider);
    return ref.refresh(homeSummaryProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(homeSummaryProvider);
    // Đang tải lại (sau khi thêm món...) vẫn giữ dữ liệu cũ, không nhấp nháy.
    final summary = async.valueOrNull;

    final Widget content;
    if (summary == null && async.hasError) {
      final e = async.error;
      content = _HomeError(
        message: e is ApiException
            ? e.friendlyMessage
            : AppMessages.loadDataFailed,
        onRetry: () => ref.invalidate(homeSummaryProvider),
      );
    } else if (summary == null) {
      // Chưa có dữ liệu → skeleton cùng khung layout.
      content = const _HomeSkeleton();
    } else {
      content = _HomeContent(summary: summary);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        color: kViolet,
        onRefresh: () => _refresh(ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            _HomeAppBar(streak: summary?.streak, points: summary?.points),
            SliverToBoxAdapter(child: content),
            // Chừa chỗ cho thanh nav đáy (+6 độ dày neu).
            const SliverPadding(
              padding: EdgeInsets.only(bottom: 116),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── App Bar ──────────────────────────────────────────────────────────────────

class _HomeAppBar extends StatelessWidget {
  final HomeStreak? streak;
  final HomePoints? points;

  const _HomeAppBar({required this.streak, required this.points});

  @override
  Widget build(BuildContext context) {
    final streak = this.streak;
    final points = this.points;
    return SliverAppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      elevation: 0,
      scrolledUnderElevation: 2,
      floating: true,
      snap: true,
      toolbarHeight: 60,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // Logo + chữ thương hiệu; cả cụm đọc là "Snaf".
            // Màn hẹp + điểm lớn: cụm logo tự thu nhỏ thay vì tràn.
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    label: 'Snaf',
                    image: true,
                    excludeSemantics: true,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppLogo(size: 32, shadow: false),
                        SizedBox(width: 8),
                        BrandWordmark(size: 26),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (streak == null || points == null) ...[
              const HomeSkel(width: 44, height: 34, radius: 17),
              const SizedBox(width: 6),
              const HomeSkel(width: 84, height: 34, radius: 17),
            ] else ...[
              _StreakPill(current: streak.current),
              const SizedBox(width: 8),
              _PointsPill(total: points.total),
            ],
          ],
        ),
      ),
    );
  }
}

class _StreakPill extends StatelessWidget {
  final int current;
  const _StreakPill({required this.current});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chuỗi $current ngày',
      excludeSemantics: true,
      child: _Pill(
        icon: Icons.local_fire_department_rounded,
        // Chuỗi đang chạy → lửa cam; chưa có chuỗi → xám.
        iconColor: current > 0 ? Colors.deepOrange.shade500 : kFaint,
        text: '$current',
      ),
    );
  }
}

class _PointsPill extends StatelessWidget {
  final int total;
  const _PointsPill({required this.total});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$total điểm',
      excludeSemantics: true,
      child: _Pill(
        icon: Icons.emoji_events_rounded,
        iconColor: AppColors.violetFocus,
        text: '${fmtInt(total)} điểm',
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;

  const _Pill(
      {required this.icon, required this.iconColor, required this.text});

  @override
  Widget build(BuildContext context) {
    return NeuChip(
      tone: NeuTones.pastelPill,
      height: 34,
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 4),
          Text(text, style: HS.pill),
        ],
      ),
    );
  }
}

// ─── Nội dung ─────────────────────────────────────────────────────────────────

class _HomeContent extends ConsumerWidget {
  final HomeSummary summary;

  const _HomeContent({required this.summary});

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
          _Greeting(
            fullName: fullName,
            sub: contextualGreeting(now.hour, summary.today, summary.streak),
          ),
          _gap,
          HomeHeroCard(today: summary.today, onOpen: openStats),
          _gap,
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
          _gap,
          // Tự kèm khoảng cách dưới; ẩn hẳn khi backend chưa có endpoint.
          HomeQuickAddCard(today: summary.today),
          HomeQualityCard(
            quality: dayQuality(todayDay?.meals),
            onOpen: openStats,
          ),
          _gap,
          _MissionsCard(missions: summary.missions, points: summary.points),
          if (insight != null) ...[
            _gap,
            _InsightCard(insight: insight),
          ],
          _gap,
          HomeStreakWeekCard(
            streak: summary.streak,
            dots: weekDots(now, dayMap, summary.streak.loggedToday),
          ),
          _gap,
          HomeWeightCard(
            points: weightSeries(now, dayMap, todayDay?.weightKg),
            loading: monthsLoading,
            weightLogged: summary.today.weightLogged,
          ),
          if (weekly != null) ...[
            _gap,
            HomeWeeklySummaryCard(data: weekly, onOpen: openStats),
          ],
          _gap,
          _Achievements(items: summary.achievements),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  final String? fullName;

  /// Câu phụ theo ngữ cảnh (xem contextualGreeting).
  final String sub;

  const _Greeting({required this.fullName, required this.sub});

  @override
  Widget build(BuildContext context) {
    // Tên gọi của người Việt là từ cuối cùng trong họ tên.
    final name = (fullName ?? '').trim().split(RegExp(r'\s+')).last;
    final hour = DateTime.now().hour;
    final hello = hour < 11
        ? 'Chào buổi sáng'
        : hour < 14
            ? 'Chào buổi trưa'
            : hour < 18
                ? 'Chào buổi chiều'
                : 'Chào buổi tối';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text.rich(
            TextSpan(
              text: name.isEmpty ? '$hello!' : '$hello, ',
              children: [
                // Tên người dùng tô tím thương hiệu cho cảm giác thân mật.
                if (name.isNotEmpty)
                  TextSpan(
                    text: '$name!',
                    style: const TextStyle(color: kViolet),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HS.greeting,
          ),
        ),
        const SizedBox(height: 4),
        Text(sub, style: HS.greetingSub),
      ],
    );
  }
}

// ─── Nhiệm vụ ─────────────────────────────────────────────────────────────────

class _MissionsCard extends StatelessWidget {
  final List<HomeMission> missions;
  final HomePoints points;

  const _MissionsCard({required this.missions, required this.points});

  @override
  Widget build(BuildContext context) {
    final done = missions.where((m) => m.completed).length;
    return NeuCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Nhiệm vụ hôm nay', style: HS.cardTitle),
              ),
              Text(
                '$done/${missions.length} · ${points.today}/${points.todayMax} điểm',
                style: HS.label,
              ),
            ],
          ),
          const SizedBox(height: 10),
          HomeBar(
            ratio: points.todayMax == 0 ? 0 : points.today / points.todayMax,
            height: 8,
            gradient: kPurpleGradient,
          ),
          const SizedBox(height: 6),
          for (final m in missions) _MissionRow(mission: m),
        ],
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  final HomeMission mission;

  const _MissionRow({required this.mission});

  @override
  Widget build(BuildContext context) {
    final m = mission;
    final ratio = m.target <= 0 ? 0.0 : (m.progress / m.target).clamp(0.0, 1.0);
    final progressText = m.target <= 1
        ? (m.completed ? 'Đã xong' : m.description)
        : '${fmtInt(m.progress)}/${fmtInt(m.target)} ${m.unit}';

    return Semantics(
      label: '${m.title}, $progressText, ${m.points} điểm'
          '${m.completed ? ', đã hoàn thành' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: m.completed ? kGreen : Colors.transparent,
                border: Border.all(
                  color: m.completed ? kGreen : AppColors.gray300,
                  width: 2,
                ),
              ),
              child: m.completed
                  ? const Icon(Icons.check_rounded,
                      size: 17, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    style: m.completed
                        ? HS.missionTitle.copyWith(color: kMuted)
                        : HS.missionTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    progressText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HS.small,
                  ),
                  if (m.target > 1 && !m.completed) ...[
                    const SizedBox(height: 5),
                    HomeBar(
                        ratio: ratio.toDouble(),
                        height: 5,
                        color: AppColors.violet400),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: m.completed
                    ? kGreen.withValues(alpha: 0.14)
                    : AppColors.secondaryA08,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '+${m.points}',
                style: GoogleFonts.baloo2(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: m.completed ? AppColors.emerald600 : kViolet,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Nhận xét từ AI Coach ─────────────────────────────────────────────────────

class _InsightCard extends ConsumerWidget {
  final HomeInsight insight;

  const _InsightCard({required this.insight});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (icon, color) = switch (insight.tone) {
      InsightTone.positive => (Icons.thumb_up_alt_rounded, kGreen),
      InsightTone.warning => (Icons.lightbulb_rounded, AppColors.warning),
      InsightTone.info => (Icons.auto_awesome_rounded, kViolet),
    };

    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nhận xét từ AI Coach', style: HS.label),
                    const SizedBox(height: 4),
                    Text(
                      insight.message,
                      style: HS.body.copyWith(color: kInk, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                // Điền sẵn câu hỏi vào ô chat — người dùng tự bấm gửi.
                ref.read(coachDraftProvider.notifier).state =
                    insight.coachPrompt;
                context.go(AppRoutes.mainMessages);
              },
              style: TextButton.styleFrom(
                foregroundColor: kViolet,
                minimumSize: const Size(0, 44),
              ),
              icon: const Icon(Icons.chat_bubble_rounded, size: 16),
              label: Text('Hỏi Coach', style: HS.link),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Thành tích ───────────────────────────────────────────────────────────────

/// Rộng 104 để ở 375px lộ một phần ô thứ 4, gợi ý có thể cuộn ngang.
const _badgeW = 104.0;
const _badgeH = 144.0;

class _Achievements extends StatelessWidget {
  final List<HomeAchievement> items;

  const _Achievements({required this.items});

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

// ─── Skeleton ─────────────────────────────────────────────────────────────────

class _SkelCard extends StatelessWidget {
  final List<Widget> children;
  const _SkelCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.neuBase,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Semantics(
      label: 'Đang tải trang chủ',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSkel(width: w * 0.6, height: 25, radius: 10),
            const SizedBox(height: 6),
            HomeSkel(width: w * 0.75, height: 15, radius: 8),
            _gap,
            const _SkelCard(children: [
              HomeSkel(width: 80, height: 20, radius: 8),
              SizedBox(height: 16),
              Center(child: HomeSkel(width: 176, height: 176, radius: 88)),
              SizedBox(height: 14),
              Center(child: HomeSkel(width: 190, height: 14, radius: 7)),
              SizedBox(height: 14),
              Center(child: HomeSkel(width: 204, height: 32, radius: 16)),
              SizedBox(height: 16),
              HomeSkel(height: 14, radius: 7),
              SizedBox(height: 8),
              HomeSkel(height: 8, radius: 8),
              SizedBox(height: 14),
              HomeSkel(height: 14, radius: 7),
              SizedBox(height: 8),
              HomeSkel(height: 8, radius: 8),
            ]),
            _gap,
            _SkelCard(children: [
              const Row(
                children: [
                  HomeSkel(width: 48, height: 48, radius: 24),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HomeSkel(width: 100, height: 13, radius: 6),
                        SizedBox(height: 6),
                        HomeSkel(width: 140, height: 20, radius: 8),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    const Expanded(child: HomeSkel(height: 56, radius: 16)),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(flex: 2, child: HomeSkel(height: 56, radius: 20)),
                  SizedBox(width: 12),
                  Expanded(child: HomeSkel(height: 56, radius: 20)),
                ],
              ),
            ]),
            _gap,
            const HomeSkel(height: 190, radius: 24),
          ],
        ),
      ),
    );
  }
}

// ─── Lỗi tải dữ liệu ──────────────────────────────────────────────────────────

class _HomeError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _HomeError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 90, 24, 0),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: kFaint),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: HS.body),
          const SizedBox(height: 16),
          NeuButton(
            onPressed: onRetry,
            tone: NeuTones.violetPink,
            width: 160,
            height: 46,
            child: Text(
              'Thử lại',
              style: GoogleFonts.baloo2(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: NeuTones.violetPink.onColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
