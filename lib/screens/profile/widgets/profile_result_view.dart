import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/models/health_profile.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/neu/neu.dart';

class ProfileResultView extends StatelessWidget {
  final NutritionTargets targets;
  final bool isSetup;
  final VoidCallback onContinue;

  const ProfileResultView({
    super.key,
    required this.targets,
    required this.isSetup,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduce ? 1 : 0.6, end: 1),
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 450),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.lavenderFill,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 56,
                      color: AppColors.violetInk,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    'Đã lưu hồ sơ!',
                    style: GoogleFonts.baloo2(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Đây là mục tiêu dinh dưỡng hàng ngày dành cho bạn.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSubtle,
                  ),
                ),
                const SizedBox(height: 24),
                NeuCard(
                  tone: NeuTones.lavenderCard,
                  raised: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  width: double.infinity,
                  child: Semantics(
                    label:
                        '${targets.calories.toStringAsFixed(0)} kilô calo mỗi ngày',
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        Text(
                          targets.calories.toStringAsFixed(0),
                          style: GoogleFonts.baloo2(
                            fontSize: 56,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: AppColors.violetInk,
                          ),
                        ),
                        Text(
                          'kcal / ngày',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _MacroTile(
                        label: 'Protein',
                        value: targets.proteinG,
                        icon: Icons.egg_alt_rounded,
                        tone: NeuTones.success,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroTile(
                        label: 'Chất béo',
                        value: targets.fatG,
                        icon: Icons.water_drop_rounded,
                        tone: NeuTones.warning,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroTile(
                        label: 'Tinh bột',
                        value: targets.carbsG,
                        icon: Icons.grain_rounded,
                        tone: NeuTones.primarySoft,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: NeuButton(
            onPressed: onContinue,
            tone: NeuTones.violetPink,
            height: 54,
            width: double.infinity,
            child: Text(
              isSetup ? 'Vào trang chủ' : 'Xong',
              style: NeuText.button16Ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  final String label;
  final double value;
  final IconData icon;
  final NeuTone tone;

  const _MacroTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label ${value.toStringAsFixed(0)} gam',
      excludeSemantics: true,
      child: NeuCard(
        tone: tone,
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          children: [
            Icon(icon, size: 24, color: tone.onColor),
            const SizedBox(height: 6),
            Text(
              '${value.toStringAsFixed(0)}g',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
