import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/models/meal_entry.dart';
import '../../../theme/app_colors.dart';
import '../../neu/neu.dart';

const _kMealTypeName = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

/// Chọn bữa: rãnh lõm 4 ô bằng nhau + thumb tím trượt; bữa đã ghi có chấm xanh.
class SuggestionsMealPicker extends StatelessWidget {
  final MealType? selected;
  final Set<MealType> logged;
  final ValueChanged<MealType> onSelect;

  const SuggestionsMealPicker({super.key, required this.selected, required this.logged, required this.onSelect});

  static const _types = MealType.values;

  @override
  Widget build(BuildContext context) {
    final idx = selected == null ? -1 : _types.indexOf(selected!);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 46,
      child: NeuSurface(
        tone: NeuTones.mainWhite,
        radius: 23,
        inset: true,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: LayoutBuilder(
            builder: (context, c) {
              final slot = c.maxWidth / _types.length;
              return Stack(
                children: [
                  if (idx >= 0)
                    AnimatedPositioned(
                      duration: reduce ? Duration.zero : const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      left: idx * slot,
                      top: 0,
                      bottom: 0,
                      width: slot,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [AppColors.violet500, AppColors.violet700],
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.violet700A35,
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      for (final t in _types) Expanded(child: _tab(t, on: t == selected)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tab(MealType t, {required bool on}) {
    final isLogged = logged.contains(t);
    return Semantics(
      button: true,
      selected: on,
      label: '${_kMealTypeName[t]!}${isLogged ? ', đã ghi' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(t),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _kMealTypeName[t]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.baloo2(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: on ? Colors.white : AppColors.plumText,
                  ),
                ),
              ),
              if (isLogged) ...[
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? AppColors.emerald200 : AppColors.green600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
