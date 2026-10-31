import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/home_summary.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/home_provider.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_style.dart';

// ─── Nhiệm vụ ─────────────────────────────────────────────────────────────────

class HomeMissionsCard extends StatelessWidget {
  final List<HomeMission> missions;
  final HomePoints points;

  const HomeMissionsCard({super.key, required this.missions, required this.points});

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

class HomeInsightCard extends ConsumerWidget {
  final HomeInsight insight;

  const HomeInsightCard({super.key, required this.insight});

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

