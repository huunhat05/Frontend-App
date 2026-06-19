import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_colors.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Thống kê', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18)),
        titleSpacing: 20,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _StatCard(
            title: 'Lượt xem dự án',
            value: '1,248',
            change: '+12%',
            positive: true,
            icon: Icons.visibility_outlined,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          _StatCard(
            title: 'Người theo dõi mới',
            value: '34',
            change: '+8%',
            positive: true,
            icon: Icons.person_add_outlined,
            color: AppColors.success,
          ),
          const SizedBox(height: 12),
          _StatCard(
            title: 'Lượt thích',
            value: '312',
            change: '-3%',
            positive: false,
            icon: Icons.favorite_outline_rounded,
            color: AppColors.error,
          ),
          const SizedBox(height: 24),
          Text('Hoạt động gần đây', style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          _ActivityChart(),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String change;
  final bool positive;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.change,
    required this.positive,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(value, style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: positive ? AppColors.successLight : AppColors.errorLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              change,
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: positive ? AppColors.success : AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityChart extends StatelessWidget {
  final _bars = const [0.4, 0.65, 0.5, 0.8, 0.6, 0.9, 0.75];
  final _days = const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  const _ActivityChart();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(_bars.length, (i) {
                final isLast = i == _bars.length - 1;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedContainer(
                          duration: Duration(milliseconds: 300 + i * 50),
                          height: 100 * _bars[i],
                          decoration: BoxDecoration(
                            gradient: isLast ? AppColors.gradient : null,
                            color: isLast ? null : AppColors.border,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: _days.map((d) => Expanded(
              child: Text(d, textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 11, color: AppColors.textHint)),
            )).toList(),
          ),
        ],
      ),
    );
  }
}
