import 'package:flutter/material.dart';

import '../../data/models/home_summary.dart';
import '../../theme/app_colors.dart';
import '../brand/app_logo.dart';
import '../neu/neu.dart';
import 'home_style.dart';

// ─── App Bar ──────────────────────────────────────────────────────────────────

class HomeAppBar extends StatelessWidget {
  final HomeStreak? streak;
  final HomePoints? points;

  const HomeAppBar({super.key, required this.streak, required this.points});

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

class HomeGreeting extends StatelessWidget {
  final String? fullName;

  /// Câu phụ theo ngữ cảnh (xem contextualGreeting).
  final String sub;

  const HomeGreeting({super.key, required this.fullName, required this.sub});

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

