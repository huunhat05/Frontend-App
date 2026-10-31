import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../theme/app_colors.dart';

const kSuggestionsInk = AppColors.ink;
const kSuggestionsMuted = AppColors.textSecondary;

class SuggestionsSectionTitle extends StatelessWidget {
  final String text;
  const SuggestionsSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.inter(
            fontSize: 12, fontWeight: FontWeight.w700, color: kSuggestionsMuted, letterSpacing: 0.2),
      );
}
