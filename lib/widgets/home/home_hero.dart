import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/home_summary.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_logic.dart';
import 'home_style.dart';

// Thẻ HERO "Hôm nay": vòng 2 lớp (ngoài = calo, trong = một macro chọn được)
// + 3 thanh macro. Mỗi con số chỉ xuất hiện một lần: calo ở vòng, gram ở thanh.

const _ringStroke = 14.0;
const _innerStroke = 7.0;
const _ringGap = 7.0;

class _MacroInfo {
  final String label;
  final String legend;
  final Color color;
  const _MacroInfo(this.label, this.legend, this.color);
}

const _macros = {
  MacroKey.protein: _MacroInfo('Đạm', 'Đạm (protein)', kViolet),
  MacroKey.carbs: _MacroInfo('Carb', 'Carb', AppColors.pink600),
  MacroKey.fat: _MacroInfo('Béo', 'Chất béo', AppColors.amber700),
};

class HomeHeroCard extends StatefulWidget {
  final HomeToday today;
  final VoidCallback onOpen;
  final double ringSize;

  const HomeHeroCard({
    super.key,
    required this.today,
    required this.onOpen,
    this.ringSize = 176,
  });

  @override
  State<HomeHeroCard> createState() => _HomeHeroCardState();
}

class _HomeHeroCardState extends State<HomeHeroCard> {
  MacroKey _macro = MacroKey.protein;

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final t = today.targets;
    final eatenOf = {
      MacroKey.protein: today.totals.proteinG,
      MacroKey.carbs: today.totals.carbsG,
      MacroKey.fat: today.totals.fatG,
    };
    final targetOf = {
      MacroKey.protein: t?.proteinG,
      MacroKey.carbs: t?.carbsG,
      MacroKey.fat: t?.fatG,
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onOpen,
      child: NeuCard(
        raised: true,
        tone: NeuTones.lavenderCard,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Hôm nay', style: HS.cardTitle)),
                Transform.translate(
                  offset: const Offset(8, 0),
                  child: Semantics(
                    label: 'Chi tiết thống kê hôm nay',
                    excludeSemantics: true,
                    child: HomeLinkButton(
                        label: 'Chi tiết', onTap: widget.onOpen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Center(
              child: _CalorieRing(
                eaten: today.totals.calories,
                target: t?.calories,
                size: widget.ringSize,
                macro: _macro,
                macroEaten: eatenOf[_macro]!,
                macroTarget: targetOf[_macro],
              ),
            ),
            const SizedBox(height: 10),
            // Chú thích: nói rõ vòng ngoài / vòng trong đang là gì.
            Text.rich(
              TextSpan(
                style: HS.small.copyWith(color: kSubtle),
                children: [
                  const TextSpan(text: 'Vòng ngoài: calo · Vòng trong: '),
                  TextSpan(
                    text: _macros[_macro]!.label,
                    style: const TextStyle(
                        color: kInk, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            Center(
              child: _MacroSwitch(
                value: _macro,
                onChanged: (m) => setState(() => _macro = m),
              ),
            ),
            const SizedBox(height: 6),
            for (final k in MacroKey.values) ...[
              _MacroRow(
                k: k,
                eaten: eatenOf[k]!,
                target: targetOf[k],
                active: k == _macro,
              ),
              if (k != MacroKey.fat) const SizedBox(height: 12),
            ],
            if (t == null) ...[
              const SizedBox(height: 12),
              Text('Hoàn thiện hồ sơ để có mục tiêu calo',
                  style: HS.small.copyWith(color: kSubtle)),
            ],
          ],
        ),
      ),
    );
  }
}

class _CalorieRing extends StatelessWidget {
  final double eaten;
  final double? target;
  final double size;
  final MacroKey macro;
  final double macroEaten;
  final double? macroTarget;

  const _CalorieRing({
    required this.eaten,
    required this.target,
    required this.size,
    required this.macro,
    required this.macroEaten,
    required this.macroTarget,
  });

  @override
  Widget build(BuildContext context) {
    final target = this.target;
    final macroTarget = this.macroTarget;
    final ratio = target == null || target <= 0
        ? 0.0
        : (eaten / target).clamp(0.0, 1.0).toDouble();
    final over = target != null && eaten > target;
    final mRatio = macroTarget == null || macroTarget <= 0
        ? 0.0
        : (macroEaten / macroTarget).clamp(0.0, 1.0).toDouble();
    final mOver =
        macroTarget != null && macroTarget > 0 && macroEaten > macroTarget;
    final info = _macros[macro]!;
    final mColor = mOver ? kOver : info.color;

    final String big;
    final String caption;
    String? sub;
    if (target == null) {
      big = fmtInt(eaten);
      caption = 'kcal đã ăn';
    } else if (over) {
      big = '+${fmtInt(eaten - target)}';
      caption = 'kcal vượt';
      sub = '${fmtInt(eaten)} / ${fmtInt(target)}';
    } else {
      big = fmtInt(target - eaten);
      caption = 'kcal còn lại';
      sub = '${fmtInt(eaten)} / ${fmtInt(target)}';
    }

    final label = target == null
        ? 'Đã ăn ${fmtInt(eaten)} kcal.'
        : over
            ? 'Calo: đã ăn ${fmtInt(eaten)} trên ${fmtInt(target)} kcal, vượt ${fmtInt(eaten - target)} kcal.'
            : 'Calo: đã ăn ${fmtInt(eaten)} trên ${fmtInt(target)} kcal, còn ${fmtInt(target - eaten)} kcal.';
    final mLabel = macroTarget == null
        ? ' Vòng trong ${info.legend}: ${fmtInt(macroEaten)} gam.'
        : ' Vòng trong ${info.legend}: ${fmtInt(macroEaten)} trên ${fmtInt(macroTarget)} gam.';

    final disc = size - 2 * (_ringStroke + _ringGap + _innerStroke + 6);

    return Semantics(
      label: label + mLabel,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, outer, __) => TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: mRatio),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (_, inner, __) => CustomPaint(
                  size: Size.square(size),
                  painter: _RingPainter(
                    outer: outer,
                    inner: inner,
                    over: over,
                    innerColor: mColor,
                  ),
                ),
              ),
            ),
            Container(
              width: disc,
              height: disc,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondaryA14,
                    offset: Offset(0, 4),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      big,
                      style: HS.baloo.copyWith(
                        fontSize: 32,
                        height: 1,
                        color: over ? kOver : kInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: HS.inter.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: over ? kOver : kSubtle,
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      sub,
                      style: HS.inter.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: kSubtle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double outer;
  final double inner;
  final bool over;
  final Color innerColor;

  _RingPainter({
    required this.outer,
    required this.inner,
    required this.over,
    required this.innerColor,
  });

  void _arc(Canvas canvas, Size size, double inset, double stroke,
      double ratio, Paint fg, Color track) {
    final r = (size.width - stroke) / 2 - inset;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    canvas.drawCircle(
      rect.center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (ratio <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * ratio,
      false,
      fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gradient = over
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.rose400, kOver],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.violet400, kViolet, AppColors.pink500],
            stops: [0, 0.55, 1],
          );
    _arc(canvas, size, 0, _ringStroke, outer,
        Paint()..shader = gradient.createShader(rect), AppColors.secondaryA12);
    _arc(canvas, size, _ringStroke + _ringGap, _innerStroke, inner,
        Paint()..color = innerColor, AppColors.inkA08);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.outer != outer ||
      old.inner != inner ||
      old.over != over ||
      old.innerColor != innerColor;
}

/// Nút chuyển macro của vòng trong. Vùng chạm 44, hình pill 32.
class _MacroSwitch extends StatelessWidget {
  final MacroKey value;
  final ValueChanged<MacroKey> onChanged;

  const _MacroSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final k in MacroKey.values)
          Semantics(
            button: true,
            selected: k == value,
            label: 'Vòng trong: ${_macros[k]!.legend}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Không để chạm lan lên thẻ hero (sẽ mở Thống kê).
              onTap: () => onChanged(k),
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 32,
                      constraints: const BoxConstraints(minWidth: 60),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k == value
                            ? _macros[k]!.color
                            : Colors.white.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(16),
                        border: k == value
                            ? null
                            : Border.all(
                                color: kSubtle.withValues(alpha: 0.25),
                                width: 1.5),
                      ),
                      child: Text(
                        _macros[k]!.label,
                        style: HS.inter.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: k == value ? Colors.white : kSubtle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Một dòng macro: nhãn + "x / y g" + thanh tiến độ. Nơi DUY NHẤT hiện gram.
class _MacroRow extends StatelessWidget {
  final MacroKey k;
  final double eaten;
  final double? target;
  final bool active;

  const _MacroRow({
    required this.k,
    required this.eaten,
    required this.target,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final info = _macros[k]!;
    final target = this.target;
    final over = target != null && target > 0 && eaten > target;
    final ratio = target == null || target <= 0 ? 0.0 : eaten / target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: info.color,
                shape: BoxShape.circle,
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: info.color.withValues(alpha: 0.2),
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(info.legend, style: HS.label.copyWith(color: kSubtle)),
            ),
            Text.rich(
              TextSpan(
                text: fmtInt(eaten),
                style: HS.baloo.copyWith(
                  fontSize: 14,
                  color: over ? kOver : kInk,
                ),
                children: [
                  TextSpan(
                    text: '${target != null ? ' / ${fmtInt(target)} g' : ' g'}'
                        '${over ? ' · vượt' : ''}',
                    style: HS.inter.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: over ? kOver : kSubtle,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        HomeBar(ratio: ratio, height: 8, color: over ? kOver : info.color),
      ],
    );
  }
}
