import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import 'coach_header.dart';
import 'coach_style.dart';

const _kStarterPrompts = [
  'Hôm nay tôi ăn ổn không?',
  'Tối nay nên ăn gì?',
  'Tuần này tôi ăn uống thế nào?',
  'Làm sao để ăn đủ protein?',
];

const _kPromptIcons = [
  Icons.fact_check_outlined,
  Icons.dinner_dining_outlined,
  Icons.insights_rounded,
  Icons.egg_alt_outlined,
];

class CoachEmptyState extends StatelessWidget {
  final ValueChanged<String> onPickPrompt;
  const CoachEmptyState({super.key, required this.onPickPrompt});

  Widget _card(int i) {
    final p = _kStarterPrompts[i];
    return _PromptCard(
      icon: _kPromptIcons[i % _kPromptIcons.length],
      label: p,
      onTap: () => onPickPrompt(p),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prompts = <Widget>[];
    for (var i = 0; i < _kStarterPrompts.length; i++) {
      if (i > 0) prompts.add(const SizedBox(height: 10));
      prompts.add(_card(i));
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CoachAvatar(size: 76),
              const SizedBox(height: 16),
              Text(
                'Chào bạn! Mình là AI Coach',
                textAlign: TextAlign.center,
                style: GoogleFonts.baloo2(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: CoachStyle.ink,
                    height: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                'Hỏi mình về bữa ăn, mục tiêu và thói quen dinh dưỡng của bạn.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 14.5, color: CoachStyle.muted, height: 1.45),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'GỢI Ý CÂU HỎI',
                    style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .8,
                        color: AppColors.coachHint),
                  ),
                ),
              ),
              ...prompts,
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.textHint),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'AI có thể sai sót và không thay thế tư vấn y tế.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.coachCaption),
                    ),
                  ),
                ],
              ),
            ],
          ),
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PromptCard({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: CoachStyle.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.violetA10,
        highlightColor: AppColors.violetA05,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.coachChipBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: CoachStyle.violet),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                        fontSize: 14.5, fontWeight: FontWeight.w600, color: CoachStyle.ink, height: 1.3),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.coachArrow),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
