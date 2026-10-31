import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/daily_nutrition.dart';
import '../../data/models/health_profile.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'stats_common.dart';

// ─── 3. Card tóm tắt dinh dưỡng ngày ────────────────────────────────────────

class StatsDailySummaryCard extends StatelessWidget {
  final DailyNutrition summary;
  final NutritionTargets? targets;
  final TextEditingController weightController;
  final bool savingWeight;
  final ValueChanged<String> onWeightSubmitted;

  const StatsDailySummaryCard({
    super.key,
    required this.summary,
    required this.targets,
    required this.weightController,
    required this.savingWeight,
    required this.onWeightSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final target = targets?.calories;
    final ring = _CalorieRing(eaten: summary.calories, target: target);
    final macros = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MacroBar(
          label: 'Đạm',
          value: summary.proteinG,
          target: targets?.proteinG,
          color: AppColors.violet500,
        ),
        const SizedBox(height: 12),
        _MacroBar(
          label: 'Tinh bột',
          value: summary.carbsG,
          target: targets?.carbsG,
          color: AppColors.green500,
        ),
        const SizedBox(height: 12),
        _MacroBar(
          label: 'Chất béo',
          value: summary.fatG,
          target: targets?.fatG,
          color: AppColors.warning,
        ),
      ],
    );
    return NeuCard(
      raised: true,
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Dinh dưỡng trong ngày',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSubtle,
                ),
              ),
              if (target != null)
                Text(
                  'Đã ăn ${statsFmtThousands(summary.calories)} / ${statsFmtThousands(target)} kcal',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, box) {
              // Cột thanh macro cạnh vòng tròn cần ~135px (ở cỡ chữ chuẩn) để
              // "Tinh bột" + "160/348g" không bị cắt. Màn hẹp hoặc cỡ chữ hệ
              // thống lớn → xếp dọc: vòng ở trên, thanh rộng hết thẻ.
              final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
              final barWidth = box.maxWidth - _CalorieRing._size - 18;
              if (barWidth / scale < 135) {
                return Column(
                  children: [
                    ring,
                    const SizedBox(height: 18),
                    macros,
                  ],
                );
              }
              return Row(
                children: [
                  ring,
                  const SizedBox(width: 18),
                  Expanded(child: macros),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.summaryDivider),
          const SizedBox(height: 12),
          _WeightRow(
            controller: weightController,
            saving: savingWeight,
            onSubmitted: onWeightSubmitted,
          ),
        ],
      ),
    );
  }
}

/// Vòng tròn calo: cung tô dần theo đã ăn / mục tiêu, giữa vòng là số CÒN LẠI
/// (thứ người dùng cần biết để quyết định bữa tiếp theo). Màu theo trạng thái
/// — cùng ngưỡng với lịch tháng: <85% đang thiếu, 85–110% đạt, >110% vượt.
class _CalorieRing extends StatelessWidget {
  final double eaten;
  final double? target;

  const _CalorieRing({required this.eaten, required this.target});

  static const double _size = 124;

  @override
  Widget build(BuildContext context) {
    final t = target;
    final hasTarget = t != null && t > 0;
    final ratio = hasTarget ? eaten / t : 0.0;
    final over = ratio > 1.10;
    final onTarget = ratio >= 0.85 && !over;

    final List<Color> colors = over
        ? const [AppColors.rose400, AppColors.rose600]
        : onTarget
            ? const [AppColors.emerald400, AppColors.green600]
            : const [AppColors.violet400, AppColors.gradientEnd];

    final String caption;
    final double number;
    if (!hasTarget) {
      caption = 'Đã ăn';
      number = eaten;
    } else if (eaten > t) {
      caption = 'Vượt';
      number = eaten - t;
    } else {
      caption = 'Còn lại';
      number = t - eaten;
    }

    return Semantics(
      label: hasTarget
          ? 'Đã ăn ${eaten.round()} trên ${t.round()} kilocalo, '
              '${caption.toLowerCase()} ${number.round()}'
          : 'Đã ăn ${eaten.round()} kilocalo',
      excludeSemantics: true,
      child: SizedBox(
        width: _size,
        height: _size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(progress: value, colors: colors),
            child: child,
          ),
          child: Padding(
            // Chữ nằm gọn trong lòng vòng dù cỡ chữ hệ thống lớn.
            padding: const EdgeInsets.all(22),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    caption,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    statsFmtThousands(number),
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: over
                          ? AppColors.rose700
                          : AppColors.ink,
                    ),
                  ),
                  Text(
                    'kcal',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final List<Color> colors;

  const _RingPainter({required this.progress, required this.colors});

  static const double _stroke = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    const start = -1.5707963267948966; // 12 giờ
    const full = 6.283185307179586;
    canvas.drawArc(
      rect,
      0,
      full,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..color = AppColors.summaryDivider,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      start,
      full * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.colors != colors;
}

/// Một chất đa lượng: nhãn + "đã ăn/mục tiêu" trên một hàng, thanh tiến độ
/// bên dưới — đủ rộng nên số không bị xuống dòng như bố cục 3 cột cũ.
class _MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final double? target;
  final Color color;

  const _MacroBar({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = target;
    final hasTarget = t != null && t > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSubtle,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              hasTarget
                  ? '${value.toStringAsFixed(0)}/${t.toStringAsFixed(0)}g'
                  : '${value.toStringAsFixed(0)}g',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: hasTarget ? (value / t).clamp(0.0, 1.0) : 0,
            minHeight: 7,
            backgroundColor: AppColors.summaryDivider,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

/// Cân nặng của ngày đang xem: một hàng mảnh cuối thẻ (nhập 1 lần/ngày nên
/// không cần chiếm 1/3 thẻ như trước).
class _WeightRow extends StatelessWidget {
  final TextEditingController controller;
  final bool saving;
  final ValueChanged<String> onSubmitted;

  const _WeightRow({
    required this.controller,
    required this.saving,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.monitor_weight_outlined,
            size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Cân nặng',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSubtle,
            ),
          ),
        ),
        SizedBox(
          width: 96,
          child: NeuTextField(
            hint: 'Nhập',
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: onSubmitted,
            main: true,
            height: 36,
            horizontalPadding: 8,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
            hintStyle: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.inputHint,
            ),
            suffixIcon: saving
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: AppColors.violet400,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'kg',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

