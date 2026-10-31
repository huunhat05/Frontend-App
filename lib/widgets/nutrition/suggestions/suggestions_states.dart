import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../theme/app_colors.dart';
import '../../neu/neu.dart';
import 'suggestions_style.dart';

class SuggestionsLoadingSkeleton extends StatefulWidget {
  const SuggestionsLoadingSkeleton({super.key});

  @override
  State<SuggestionsLoadingSkeleton> createState() => SuggestionsLoadingSkeletonState();
}

class SuggestionsLoadingSkeletonState extends State<SuggestionsLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải gợi ý',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 1, end: 0.55).animate(_ctrl),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              children: [
                for (final h in const [44.0, 76.0, 132.0, 132.0])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      height: h,
                      decoration: BoxDecoration(
                        color: AppColors.neuLavenderCard,
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SuggestionsMessageBlock extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SuggestionsMessageBlock({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.textHint),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: kSuggestionsInk),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            NeuButton(
              onPressed: onAction,
              tone: NeuTones.violetPink,
              width: 200,
              height: 48,
              child: Text(actionLabel!, style: NeuText.button16Ink),
            ),
          ],
        ],
      ),
    );
  }
}
