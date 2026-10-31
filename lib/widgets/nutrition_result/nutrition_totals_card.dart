import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../neu/neu.dart';
import 'result_style.dart';

/// Thẻ tổng calo + 3 macro của bữa đang chỉnh.
class NutritionTotalsCard extends StatelessWidget {
  final double calories;
  final double fatG;
  final double carbsG;
  final double proteinG;

  const NutritionTotalsCard({
    super.key,
    required this.calories,
    required this.fatG,
    required this.carbsG,
    required this.proteinG,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      raised: true,
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Calo & dinh dưỡng',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ResultStyle.ink,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(flex: 4, child: _calorieCard()),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: _macroColumn()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _calorieCard() {
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: ResultStyle.purpleGradient,
            ),
            child: const Icon(Icons.bolt, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 10),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: calories.toStringAsFixed(0),
                  style: GoogleFonts.inter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: ResultStyle.ink,
                  ),
                ),
                TextSpan(
                  text: ' kcal',
                  style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text('Calo', style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted)),
        ],
      ),
    );
  }

  Widget _macroColumn() {
    final macros = [
      _MacroData(
        label: 'Chất béo',
        value: '${fatG.toStringAsFixed(0)}g',
        gradient: ResultStyle.yellowGradient,
        icon: Icons.water_drop_rounded,
      ),
      _MacroData(
        label: 'Tinh bột',
        value: '${carbsG.toStringAsFixed(0)}g',
        gradient: ResultStyle.greenGradient,
        icon: Icons.grain_rounded,
      ),
      _MacroData(
        label: 'Protein',
        value: '${proteinG.toStringAsFixed(0)}g',
        gradient: ResultStyle.yellowGradient,
        icon: Icons.fitness_center_rounded,
      ),
    ];

    return Column(
      children: macros
          .map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _macroRow(m),
            ),
          )
          .toList(),
    );
  }

  Widget _macroRow(_MacroData m) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration:
              BoxDecoration(shape: BoxShape.circle, gradient: m.gradient),
          child: Icon(m.icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.value,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: ResultStyle.ink,
              ),
            ),
            Text(m.label,
                style: GoogleFonts.inter(fontSize: 11, color: ResultStyle.muted)),
          ],
        ),
      ],
    );
  }
}

// ─── Data class cho macro ─────────────────────────────────────────────────────

class _MacroData {
  final String label;
  final String value;
  final LinearGradient gradient;
  final IconData icon;

  const _MacroData({
    required this.label,
    required this.value,
    required this.gradient,
    required this.icon,
  });
}
