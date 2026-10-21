import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../data/models/home_summary.dart';
import '../../data/models/meal_entry.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/responsive.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/suggestions_sheet.dart';

// ─── Trang chủ ────────────────────────────────────────────────────────────────
// "Hôm nay làm gì & giữ động lực" — khác tab Thống kê (xem số liệu chi tiết):
//   1. Dòng tóm tắt calo hôm nay (bấm → Thống kê)
//   2. Bữa tiếp theo + chụp món / xem gợi ý
//   3. Nhiệm vụ hằng ngày & điểm, chuỗi ngày
//   4. Nhận xét từ AI Coach
//   5. Thành tích (huy hiệu)
// Dữ liệu: homeSummaryProvider (GET /home).

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);
const _kFaint = Color(0xFF9CA3AF);
const _kViolet = Color(0xFF7C3AED);
const _kGreen = Color(0xFF10B981);

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

// Cached text styles — GoogleFonts chỉ resolve một lần cho cả process.
class _HS {
  static final appBarTitle = GoogleFonts.balooBhai2(
    fontSize: 32,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    height: 1,
    letterSpacing: -0.5,
  );
  static final pill = GoogleFonts.balooBhai2(
    fontSize: 12,
    color: Colors.black87,
    height: 1,
    fontWeight: FontWeight.w600,
  );
  static final greeting = GoogleFonts.baloo2(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.15,
  );
  static final greetingSub = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: _kMuted,
  );
  static final greetingLarge = GoogleFonts.baloo2(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.15,
  );
  static final greetingSubLarge = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: _kMuted,
  );
  static final cardTitle = GoogleFonts.baloo2(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.2,
  );
  static final label = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: _kMuted,
  );
  static final body = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: _kMuted,
    height: 1.4,
  );
  static final bigNumber = GoogleFonts.baloo2(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.05,
  );
  static final small = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: _kFaint,
  );
  static final link = GoogleFonts.inter(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: _kViolet,
  );
  static final onGradientTitle = GoogleFonts.baloo2(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 1.15,
  );
  static final onGradient = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: Colors.white,
    height: 1.4,
  );
  static final onGradientLabel = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.3,
  );
  static final actionOnWhite = GoogleFonts.baloo2(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: _kViolet,
  );
  static final missionTitle = GoogleFonts.inter(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    color: _kInk,
  );
  static final badgeTitle = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: _kInk,
    height: 1.2,
  );
}

/// 1280 → "1.280" (dấu chấm ngăn nghìn kiểu Việt Nam).
String _fmtInt(num v) {
  final s = v.round().abs().toString();
  final buf = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

const _kMealLabel = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(homeSummaryProvider);
    // Đang tải lại (sau khi thêm món...) vẫn giữ dữ liệu cũ, không nhấp nháy.
    final summary = async.valueOrNull;

    final Widget content;
    if (summary != null) {
      content = _HomeContent(summary: summary);
    } else if (async.hasError) {
      final e = async.error;
      content = _HomeError(
        message: e is ApiException
            ? e.friendlyMessage
            : 'Không tải được dữ liệu, vui lòng thử lại.',
        onRetry: () => ref.invalidate(homeSummaryProvider),
      );
    } else {
      content = const Padding(
        padding: EdgeInsets.only(top: 120),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFA78BFA)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        color: _kViolet,
        onRefresh: () => ref.refresh(homeSummaryProvider.future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // PC: thanh bên đã có logo, chuỗi / điểm chuyển xuống cạnh lời chào.
            if (!context.isDesktop)
              _HomeAppBar(streak: summary?.streak, points: summary?.points),
            SliverToBoxAdapter(child: content),
            // Mobile: chừa chỗ cho thanh nav đáy (+6 độ dày neu).
            SliverPadding(
              padding: EdgeInsets.only(bottom: context.isWide ? 40 : 116),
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
    final current = streak?.current ?? 0;
    return SliverAppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      elevation: 0,
      scrolledUnderElevation: 2,
      floating: true,
      snap: true,
      toolbarHeight: 64,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            Text('Snaf', style: _HS.appBarTitle),
            const Spacer(),
            _StreakPill(current: current),
            const SizedBox(width: 6),
            _PointsPill(total: points?.total ?? 0),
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
        iconColor: current > 0 ? Colors.deepOrange.shade500 : _kFaint,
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
        iconColor: const Color(0xFF7B5EA7),
        text: '${_fmtInt(total)} điểm',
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
          Text(text, style: _HS.pill),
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

    final greeting = _Greeting(fullName: fullName, streak: summary.streak);
    final today = _TodayStrip(today: summary.today);
    final nextMeal = _NextMealCard(today: summary.today);
    final streakPoints =
        _StreakPointsRow(streak: summary.streak, points: summary.points);
    final missions =
        _MissionsCard(missions: summary.missions, points: summary.points);
    final insight = summary.insight;
    final insightCard = insight == null ? null : _InsightCard(insight: insight);
    final achievements = _Achievements(items: summary.achievements);

    return LayoutBuilder(
      builder: (context, c) {
        // PC: lời chào lớn + chuỗi/điểm trên một dòng; cột trái là việc cần
        // làm hôm nay, cột phải là nhiệm vụ + nhận xét; huy hiệu xếp lưới
        // (không cuộn ngang — cuộn ngang bằng chuột rất khó dùng).
        if (context.isDesktop) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Greeting(
                        fullName: fullName,
                        streak: summary.streak,
                        large: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    _StreakPill(current: summary.streak.current),
                    const SizedBox(width: 8),
                    _PointsPill(total: summary.points.total),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          today,
                          const SizedBox(height: 16),
                          nextMeal,
                          const SizedBox(height: 16),
                          streakPoints,
                          if (insightCard != null) ...[
                            const SizedBox(height: 16),
                            insightCard,
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(flex: 5, child: missions),
                  ],
                ),
                const SizedBox(height: 28),
                _Achievements(items: summary.achievements, wrap: true),
              ],
            ),
          );
        }

        // Màn rộng vừa (tablet): 2 cột, thành tích trải ngang bên dưới.
        if (c.maxWidth >= kWideContentWidth) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                greeting,
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          today,
                          const SizedBox(height: 16),
                          nextMeal,
                          const SizedBox(height: 16),
                          streakPoints,
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          missions,
                          if (insightCard != null) ...[
                            const SizedBox(height: 16),
                            insightCard,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                achievements,
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              greeting,
              const SizedBox(height: 14),
              today,
              const SizedBox(height: 14),
              nextMeal,
              const SizedBox(height: 14),
              streakPoints,
              const SizedBox(height: 14),
              missions,
              if (insightCard != null) ...[
                const SizedBox(height: 14),
                insightCard,
              ],
              const SizedBox(height: 22),
              achievements,
            ],
          ),
        );
      },
    );
  }
}

class _Greeting extends StatelessWidget {
  final String? fullName;
  final HomeStreak streak;

  /// PC: cỡ chữ tiêu đề trang.
  final bool large;

  const _Greeting({
    required this.fullName,
    required this.streak,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    // Tên gọi của người Việt là từ cuối cùng trong họ tên.
    final parts = (fullName ?? '').trim().split(RegExp(r'\s+'));
    final name = parts.last;
    final hour = DateTime.now().hour;
    final hello = hour < 11
        ? 'Chào buổi sáng'
        : hour < 14
            ? 'Chào buổi trưa'
            : hour < 18
                ? 'Chào buổi chiều'
                : 'Chào buổi tối';
    final sub = streak.loggedToday
        ? 'Hôm nay bạn đã bắt đầu ghi rồi, tiếp tục nhé.'
        : streak.current > 0
            ? 'Ghi một bữa hôm nay để giữ chuỗi ${streak.current} ngày.'
            : 'Ghi bữa đầu tiên để bắt đầu chuỗi ngày của bạn.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name.isEmpty ? '$hello!' : '$hello, $name!',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: large ? _HS.greetingLarge : _HS.greeting,
        ),
        const SizedBox(height: 2),
        Text(sub, style: large ? _HS.greetingSubLarge : _HS.greetingSub),
      ],
    );
  }
}

// ─── 1. Tóm tắt hôm nay ───────────────────────────────────────────────────────

class _TodayStrip extends StatelessWidget {
  final HomeToday today;

  const _TodayStrip({required this.today});

  @override
  Widget build(BuildContext context) {
    final eaten = today.totals.calories;
    final target = today.targets?.calories;
    final ratio = (target == null || target <= 0)
        ? 0.0
        : (eaten / target).clamp(0.0, 1.0);
    final String note;
    if (target == null) {
      note = 'Hoàn thiện hồ sơ để có mục tiêu calo';
    } else if (eaten > target) {
      note = 'Vượt ${_fmtInt(eaten - target)} kcal';
    } else {
      note = 'Còn ${_fmtInt(target - eaten)} kcal';
    }

    return Semantics(
      button: true,
      label: 'Hôm nay đã ăn ${_fmtInt(eaten)} kcal. $note. Xem chi tiết',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.go(AppRoutes.mainStats),
        child: NeuCard(
          raised: true,
          tone: NeuTones.lavenderCard,
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Hôm nay', style: _HS.label)),
                  Text('Chi tiết', style: _HS.link),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: _kViolet),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(_fmtInt(eaten), style: _HS.bigNumber),
                  const SizedBox(width: 5),
                  Text(
                    target != null ? '/ ${_fmtInt(target)} kcal' : 'kcal',
                    style: _HS.body,
                  ),
                  Expanded(
                    child: Text(
                      note,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      style: _HS.label.copyWith(
                        color: target != null && eaten > target
                            ? const Color(0xFFF43F5E)
                            : _kMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _Bar(
                    ratio: ratio.toDouble(),
                    height: 10,
                    gradient: _kPurpleGradient),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thanh tiến độ bo tròn, có animation khi giá trị đổi.
class _Bar extends StatelessWidget {
  final double ratio;
  final double height;
  final Gradient? gradient;
  final Color? color;

  const _Bar({
    required this.ratio,
    this.height = 6,
    this.gradient,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height);
    return ClipRRect(
      borderRadius: r,
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x1F7C3AED)),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0).toDouble()),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: gradient,
                    color: gradient == null ? color : null,
                    borderRadius: r,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── 2. Bữa tiếp theo ─────────────────────────────────────────────────────────

/// Bữa nên ghi tiếp theo theo giờ hiện tại; null khi đã ghi đủ 3 bữa chính.
MealType? _nextMeal(Set<MealType> logged, int hour) {
  const mains = [MealType.breakfast, MealType.lunch, MealType.dinner];
  // Khung giờ khớp với backend (MealType.inferFromTime).
  final byTime = hour >= 5 && hour < 10
      ? MealType.breakfast
      : hour >= 10 && hour < 14
          ? MealType.lunch
          : hour >= 17 && hour < 22
              ? MealType.dinner
              : MealType.snack;
  if (!logged.contains(byTime)) {
    // Giờ ăn phụ nhưng còn thiếu bữa chính trước đó thì vẫn mời bữa phụ.
    return byTime;
  }
  final from = mains.indexOf(byTime);
  for (var i = from < 0 ? 0 : from + 1; i < mains.length; i++) {
    if (!logged.contains(mains[i])) return mains[i];
  }
  return mains.every(logged.contains)
      ? null
      : mains.firstWhere((m) => !logged.contains(m));
}

class _NextMealCard extends StatelessWidget {
  final HomeToday today;

  const _NextMealCard({required this.today});

  static const _gradients = {
    MealType.breakfast: [Color(0xFF38BDF8), Color(0xFF818CF8)],
    MealType.lunch: [Color(0xFFFBBF24), Color(0xFFF97316)],
    MealType.dinner: [Color(0xFFF472B6), Color(0xFFA855F7)],
    MealType.snack: [Color(0xFF34D399), Color(0xFF14B8A6)],
  };
  static const _icons = {
    MealType.breakfast: Icons.wb_twilight_rounded,
    MealType.lunch: Icons.wb_sunny_rounded,
    MealType.dinner: Icons.nightlight_round,
    MealType.snack: Icons.cookie_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final meal = _nextMeal(today.loggedMealTypes, DateTime.now().hour);
    final targets = today.targets;
    final colors = meal == null
        ? const [Color(0xFF34D399), Color(0xFF10B981)]
        : _gradients[meal]!;

    final String title;
    final String subtitle;
    if (meal == null) {
      title = 'Đã ghi đủ 3 bữa chính';
      subtitle = 'Tuyệt vời! Còn ăn thêm gì thì ghi vào bữa phụ nhé.';
    } else {
      title = _kMealLabel[meal]!;
      if (targets == null) {
        subtitle = 'Chụp món để Snaf tính calo và dinh dưỡng giúp bạn.';
      } else {
        final kcal = targets.calories - today.totals.calories;
        final protein = targets.proteinG - today.totals.proteinG;
        subtitle = kcal <= 0
            ? 'Bạn đã đủ calo hôm nay, nên chọn món thật nhẹ.'
            : 'Hôm nay còn ${_fmtInt(kcal)} kcal'
                '${protein > 0 ? ' và ${_fmtInt(protein)}g protein' : ''}.';
      }
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NeuRadius.card),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.35),
            offset: const Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal == null ? 'HÔM NAY' : 'BỮA TIẾP THEO',
                      style: _HS.onGradientLabel,
                    ),
                    const SizedBox(height: 4),
                    Text(title, style: _HS.onGradientTitle),
                    const SizedBox(height: 4),
                    Text(subtitle, style: _HS.onGradient),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  meal == null ? Icons.check_rounded : _icons[meal],
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _WhiteAction(
                  icon: Icons.photo_camera_rounded,
                  label: 'Chụp món',
                  // push giữ shell sống bên dưới — xem MainShell._onNavTap.
                  onTap: () => context.push(
                    '${AppRoutes.mainCamera}?from=${AppRoutes.mainHome}',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WhiteAction(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Xem gợi ý',
                  onTap: () =>
                      showSuggestionsSheet(context, date: DateTime.now()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhiteAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _WhiteAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: _kViolet),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _HS.actionOnWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── 3. Chuỗi ngày, điểm & nhiệm vụ ───────────────────────────────────────────

class _StreakPointsRow extends StatelessWidget {
  final HomeStreak streak;
  final HomePoints points;

  const _StreakPointsRow({required this.streak, required this.points});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              icon: Icons.local_fire_department_rounded,
              iconColor:
                  streak.current > 0 ? Colors.deepOrange.shade500 : _kFaint,
              value: '${streak.current}',
              unit: 'ngày liên tục',
              footer: 'Kỷ lục: ${streak.best} ngày',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatTile(
              icon: Icons.emoji_events_rounded,
              iconColor: const Color(0xFFF59E0B),
              value: _fmtInt(points.total),
              unit: 'điểm',
              footer: 'Hôm nay: +${points.today}',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String unit;
  final String footer;

  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.unit,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      radius: 22,
      depth: NeuDepth.m,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          NeuSurface(
            tone: NeuTones.mainWhite,
            radius: 14,
            depth: NeuDepth.s,
            flat: true,
            width: 42,
            height: 42,
            child: Icon(icon, size: 24, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(value, style: _HS.bigNumber.copyWith(fontSize: 22)),
                      const SizedBox(width: 4),
                      Text(unit, style: _HS.small),
                    ],
                  ),
                ),
                Text(
                  footer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _HS.small.copyWith(color: _kMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionsCard extends StatelessWidget {
  final List<HomeMission> missions;
  final HomePoints points;

  const _MissionsCard({required this.missions, required this.points});

  @override
  Widget build(BuildContext context) {
    final done = missions.where((m) => m.completed).length;
    return NeuCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Nhiệm vụ hôm nay', style: _HS.cardTitle),
              ),
              Text(
                '$done/${missions.length} · ${points.today}/${points.todayMax} điểm',
                style: _HS.label,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Bar(
            ratio: points.todayMax == 0 ? 0 : points.today / points.todayMax,
            height: 8,
            gradient: _kPurpleGradient,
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
        : '${_fmtInt(m.progress)}/${_fmtInt(m.target)} ${m.unit}';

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
                color: m.completed ? _kGreen : Colors.transparent,
                border: Border.all(
                  color: m.completed ? _kGreen : const Color(0xFFD1D5DB),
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
                        ? _HS.missionTitle.copyWith(color: _kMuted)
                        : _HS.missionTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    progressText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _HS.small,
                  ),
                  if (m.target > 1 && !m.completed) ...[
                    const SizedBox(height: 5),
                    _Bar(
                        ratio: ratio.toDouble(),
                        height: 5,
                        color: const Color(0xFFA78BFA)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: m.completed
                    ? _kGreen.withValues(alpha: 0.14)
                    : const Color(0x147C3AED),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '+${m.points}',
                style: GoogleFonts.baloo2(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: m.completed ? const Color(0xFF059669) : _kViolet,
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

// ─── 4. Nhận xét từ AI Coach ──────────────────────────────────────────────────

class _InsightCard extends ConsumerWidget {
  final HomeInsight insight;

  const _InsightCard({required this.insight});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (icon, color) = switch (insight.tone) {
      InsightTone.positive => (Icons.thumb_up_alt_rounded, _kGreen),
      InsightTone.warning => (Icons.lightbulb_rounded, const Color(0xFFF59E0B)),
      InsightTone.info => (Icons.auto_awesome_rounded, _kViolet),
    };

    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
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
                    Text('Nhận xét từ AI Coach', style: _HS.label),
                    const SizedBox(height: 4),
                    Text(
                      insight.message,
                      style: _HS.body.copyWith(color: _kInk, fontSize: 13.5),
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
              style: TextButton.styleFrom(foregroundColor: _kViolet),
              icon: const Icon(Icons.chat_bubble_rounded, size: 16),
              label: Text('Hỏi Coach', style: _HS.link),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 5. Thành tích ────────────────────────────────────────────────────────────

class _Achievements extends StatelessWidget {
  final List<HomeAchievement> items;

  /// PC: xếp lưới xuống dòng thay vì dải cuộn ngang.
  final bool wrap;

  const _Achievements({required this.items, this.wrap = false});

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
            Expanded(child: Text('Thành tích', style: _HS.cardTitle)),
            Text('$unlocked/${items.length} huy hiệu', style: _HS.label),
          ],
        ),
        const SizedBox(height: 10),
        if (wrap)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final a in sorted)
                SizedBox(height: 138, child: _BadgeTile(item: a)),
            ],
          )
        else
          SizedBox(
            height: 150,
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
    'STREAK_3': [Color(0xFFFDBA74), Color(0xFFF97316)],
    'STREAK_7': [Color(0xFFFB923C), Color(0xFFEF4444)],
    'STREAK_30': [Color(0xFFFBBF24), Color(0xFFD97706)],
    'TARGET_7': [Color(0xFF6EE7B7), Color(0xFF10B981)],
    'WEIGHT_5': [Color(0xFF67E8F9), Color(0xFF38BDF8)],
    'POINTS_1000': [Color(0xFFFDE68A), Color(0xFFF59E0B)],
  };

  @override
  Widget build(BuildContext context) {
    final a = item;
    final colors =
        _gradients[a.code] ?? const [Color(0xFFA78BFA), Color(0xFF818CF8)];
    final ratio = a.target == 0 ? 0.0 : a.progress / a.target;

    return Tooltip(
      message: a.description,
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: '${a.title}. ${a.description} '
            '${a.unlocked ? 'Đã đạt' : '${a.progress}/${a.target}'}',
        excludeSemantics: true,
        child: NeuCard(
          width: 108,
          radius: 22,
          depth: NeuDepth.m,
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: a.unlocked
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: colors,
                        )
                      : null,
                  color: a.unlocked ? null : const Color(0xFFE5E7EB),
                ),
                child: Icon(
                  _icons[a.code] ?? Icons.star_rounded,
                  size: 24,
                  color: a.unlocked ? Colors.white : _kFaint,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  a.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: a.unlocked
                      ? _HS.badgeTitle
                      : _HS.badgeTitle.copyWith(color: _kMuted),
                ),
              ),
              if (a.unlocked)
                Text(
                  'Đã đạt',
                  style: _HS.small.copyWith(
                    color: const Color(0xFF059669),
                    fontWeight: FontWeight.w700,
                  ),
                )
              else ...[
                _Bar(ratio: ratio, height: 5, color: const Color(0xFFA78BFA)),
                const SizedBox(height: 4),
                Text('${a.progress}/${a.target}', style: _HS.small),
              ],
            ],
          ),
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
          const Icon(Icons.cloud_off_rounded, size: 40, color: _kFaint),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: _HS.body),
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
