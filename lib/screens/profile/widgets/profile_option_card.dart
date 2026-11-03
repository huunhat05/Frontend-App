import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/models/health_profile.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/neu/neu.dart';

extension GenderUi on Gender {
  IconData get icon => switch (this) {
        Gender.male => Icons.male_rounded,
        Gender.female => Icons.female_rounded,
        Gender.other => Icons.transgender_rounded,
      };
}

extension ActivityLevelUi on ActivityLevel {
  IconData get icon => switch (this) {
        ActivityLevel.sedentary => Icons.weekend_rounded,
        ActivityLevel.light => Icons.directions_walk_rounded,
        ActivityLevel.moderate => Icons.directions_run_rounded,
        ActivityLevel.active => Icons.fitness_center_rounded,
        ActivityLevel.veryActive => Icons.local_fire_department_rounded,
      };

  String get description => switch (this) {
        ActivityLevel.sedentary => 'Ngồi nhiều, hầu như không tập thể dục',
        ActivityLevel.light => 'Tập nhẹ 1–3 buổi mỗi tuần',
        ActivityLevel.moderate => 'Tập vừa phải 3–5 buổi mỗi tuần',
        ActivityLevel.active => 'Tập cường độ cao 6–7 buổi mỗi tuần',
        ActivityLevel.veryActive => 'Lao động nặng hoặc tập 2 lần mỗi ngày',
      };
}

extension GoalUi on Goal {
  IconData get icon => switch (this) {
        Goal.lose => Icons.trending_down_rounded,
        Goal.maintain => Icons.balance_rounded,
        Goal.gain => Icons.trending_up_rounded,
      };

  String get description => switch (this) {
        Goal.lose => 'Giảm mỡ, ăn ít calo hơn mức tiêu hao',
        Goal.maintain => 'Giữ cân nặng hiện tại ổn định',
        Goal.gain => 'Tăng cân và khối lượng cơ lành mạnh',
      };
}

/// Thẻ chọn một trong nhiều. [vertical] = icon trên, chữ dưới (lưới 3 cột);
/// ngược lại là hàng ngang full-width kèm mô tả.
class ProfileOptionCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? description;
  final bool selected;
  final bool vertical;
  final VoidCallback onTap;

  const ProfileOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.description,
    this.vertical = false,
  });

  @override
  State<ProfileOptionCard> createState() => _ProfileOptionCardState();
}

class _ProfileOptionCardState extends State<ProfileOptionCard> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    final iconBox = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: sel ? Colors.white : AppColors.lavenderFill,
      ),
      child: Icon(widget.icon, size: 24, color: AppColors.violetInk),
    );
    final title = Text(
      widget.title,
      textAlign: widget.vertical ? TextAlign.center : TextAlign.start,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: sel ? AppColors.violetInk : AppColors.ink,
      ),
    );

    final Widget content = widget.vertical
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [iconBox, const SizedBox(height: 8), title],
          )
        : Row(
            children: [
              iconBox,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    title,
                    if (widget.description != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.description!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.35,
                          color: sel
                              ? AppColors.violetInk
                              : AppColors.textSubtle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                sel
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 24,
                color: sel ? AppColors.violetInk : AppColors.gray300,
              ),
            ],
          );

    return Semantics(
      button: true,
      selected: sel,
      inMutuallyExclusiveGroup: true,
      label: widget.description == null
          ? widget.title
          : '${widget.title}. ${widget.description}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: NeuSurface(
          tone: sel ? NeuTones.violet : NeuTones.mainWhite,
          radius: widget.vertical ? 22 : NeuRadius.listItem,
          depth: NeuDepth.s,
          inset: _down,
          flat: !sel,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.vertical ? 104 : 68),
            child: Padding(
              padding: widget.vertical
                  ? const EdgeInsets.symmetric(horizontal: 6, vertical: 12)
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileFieldLabel extends StatelessWidget {
  final String text;
  const ProfileFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textSubtle,
        ),
      );
}

/// Nhãn + nội dung ô nhập.
class ProfileField extends StatelessWidget {
  final String label;
  final Widget child;
  const ProfileField({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [ProfileFieldLabel(label), const SizedBox(height: 8), child],
      );
}
