import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/health_profile.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';

class ProfileStatsRow extends ConsumerWidget {
  const ProfileStatsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeSummaryProvider).valueOrNull;
    String n(int? v) => v == null ? '—' : '$v';
    return NeuCard(
      radius: NeuRadius.listItem,
      depth: 5,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          _StatItem(value: n(home?.streak.current), label: 'Chuỗi ngày'),
          _Vline(),
          _StatItem(value: n(home?.streak.best), label: 'Kỷ lục'),
          _Vline(),
          _StatItem(value: n(home?.points.total), label: 'Điểm'),
        ],
      ),
    );
  }
}

/// Chỉ số cơ thể lấy từ hồ sơ sức khỏe; chạm để sửa. Hồ sơ chưa xong → lời
/// mời hoàn thiện thay cho các ô trống.
class ProfileBodyCard extends ConsumerWidget {
  const ProfileBodyCard({super.key});

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _bmiLabel(double bmi) {
    if (bmi < 18.5) return 'Thiếu cân';
    if (bmi < 25) return 'Bình thường';
    if (bmi < 30) return 'Thừa cân';
    return 'Béo phì';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HealthProfile? p = ref.watch(profileNotifierProvider).valueOrNull;
    final h = p?.heightCm;
    final w = p?.weightKg;
    final Widget child;
    if (p == null || h == null || w == null || h <= 0) {
      child = Row(
        children: [
          const Icon(Icons.monitor_weight_outlined,
              size: 22, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Hoàn thiện hồ sơ để Snaf tính mục tiêu calo cho bạn.',
              style: GoogleFonts.inter(
                  fontSize: 13, color: AppColors.textSecondary, height: 1.4),
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.textHint, size: 18),
        ],
      );
    } else {
      final bmi = w / ((h / 100) * (h / 100));
      final target = p.targetWeightKg;
      final kcal = p.targets?.calories;
      child = Column(
        children: [
          Row(
            children: [
              _StatItem(value: '${_num(w)} kg', label: 'Cân nặng'),
              _Vline(),
              _StatItem(value: '${_num(h)} cm', label: 'Chiều cao'),
              _Vline(),
              _StatItem(value: bmi.toStringAsFixed(1), label: 'BMI'),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          _BodyLine(
            icon: Icons.monitor_weight_outlined,
            label: 'Phân loại BMI',
            value: _bmiLabel(bmi),
          ),
          const SizedBox(height: 8),
          _BodyLine(
            icon: Icons.local_fire_department_outlined,
            label: 'Mục tiêu calo',
            value: kcal != null ? '${kcal.toStringAsFixed(0)} kcal/ngày' : '—',
          ),
          if (target != null) ...[
            const SizedBox(height: 8),
            _BodyLine(
              icon: Icons.flag_outlined,
              label: 'Cân nặng mục tiêu',
              value: '${_num(target)} kg',
            ),
          ],
          if (p.activityLevel != null) ...[
            const SizedBox(height: 8),
            _BodyLine(
              icon: Icons.directions_run_rounded,
              label: 'Mức vận động',
              value: p.activityLevel!.label,
            ),
          ],
        ],
      );
    }
    return Semantics(
      button: true,
      label: 'Chỉnh sửa chỉ số cơ thể',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push(AppRoutes.profileEdit),
        child: NeuCard(
          radius: NeuRadius.listItem,
          depth: 5,
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

class _BodyLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _BodyLine(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label,
              style: GoogleFonts.inter(
                  fontSize: 13, color: AppColors.textSecondary)),
        ),
        Text(value,
            style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary)),
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;

  const _StatItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style:
                GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Vline extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 36,
        color: AppColors.border,
        margin: const EdgeInsets.symmetric(horizontal: 4),
      );
}
