import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/models/suggestion.dart';
import '../../../theme/app_colors.dart';
import '../../neu/neu.dart';
import 'suggestions_style.dart';

class SuggestionsMacroTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final Color bg;

  const SuggestionsMacroTile({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: value,
                style: GoogleFonts.inter(
                    fontSize: 15, fontWeight: FontWeight.w800, height: 1.2, color: kSuggestionsInk),
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: GoogleFonts.inter(
                        fontSize: 10.5, fontWeight: FontWeight.w600, color: kSuggestionsMuted),
                  ),
                ],
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 3),
          Text(label,
              style: GoogleFonts.inter(
                  fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class SuggestionsMacroPill extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const SuggestionsMacroPill({super.key, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.sheetSurface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            '$label ${value.toStringAsFixed(0)}g',
            style: GoogleFonts.inter(
                fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.plumText),
          ),
        ],
      ),
    );
  }
}

class SuggestionsCard extends StatelessWidget {
  final NutritionSuggestion suggestion;
  final bool added;
  final bool loading;
  final VoidCallback onAdd;

  const SuggestionsCard({
    super.key,
    required this.suggestion,
    required this.added,
    required this.loading,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final qtyStr = s.quantity != null
        ? '${_fmtNum(s.quantity!)}${s.unit != null ? ' ${s.unit}' : ''}'
        : (s.unit ?? '');
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.all(14),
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
                      s.name,
                      style: GoogleFonts.inter(
                          fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35, color: kSuggestionsInk),
                    ),
                    if (qtyStr.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(qtyStr, style: GoogleFonts.inter(fontSize: 12, color: kSuggestionsMuted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.tipVioletBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${s.calories.toStringAsFixed(0)} kcal',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.violet700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              SuggestionsMacroPill(label: 'Đạm', value: s.proteinG, color: AppColors.amber600),
              SuggestionsMacroPill(label: 'Béo', value: s.fatG, color: AppColors.yellow500),
              SuggestionsMacroPill(label: 'Bột', value: s.carbsG, color: AppColors.green600),
            ],
          ),
          if (s.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.reason,
              style: GoogleFonts.inter(
                  fontSize: 12.5, height: 1.45, color: AppColors.plumTextSoft),
            ),
          ],
          const SizedBox(height: 12),
          NeuButton(
            onPressed: added ? null : onAdd,
            loading: loading && !added,
            tone: added ? NeuTones.success : NeuTones.violetPink,
            height: 44,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(added ? Icons.check_rounded : Icons.add_rounded, size: 18),
                const SizedBox(width: 6),
                Text(
                  added ? 'Đã thêm vào nhật ký' : 'Thêm vào nhật ký',
                  style: NeuText.button16Ink.copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtNum(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}
