import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/api_response.dart';
import '../../data/models/home_summary.dart';
import '../../providers/home_provider.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/profile_provider.dart';
import '../app_toast.dart';
import '../neu/neu.dart';
import 'home_logic.dart';
import 'home_style.dart';

// Các thẻ theo dõi của trang chủ: chuỗi tuần, cân nặng, tổng kết tuần.

// ── Chuỗi ngày + 7 chấm của tuần ──────────────────────────────────────────────

class HomeStreakWeekCard extends StatelessWidget {
  final HomeStreak streak;
  final List<WeekDot> dots;

  const HomeStreakWeekCard({super.key, required this.streak, required this.dots});

  @override
  Widget build(BuildContext context) {
    final lit = dots.where((d) => d.lit).length;
    return NeuCard(
      radius: 24,
      depth: NeuDepth.m,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NeuSurface(
                tone: NeuTones.mainWhite,
                radius: 14,
                depth: NeuDepth.s,
                flat: true,
                width: 42,
                height: 42,
                child: Icon(
                  Icons.local_fire_department_rounded,
                  size: 24,
                  color: streak.current > 0 ? kDeepOrange : kFaint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: '${streak.current}',
                        style: HS.bigNumber.copyWith(fontSize: 22),
                        children: [
                          TextSpan(text: ' ngày liên tục', style: HS.small),
                        ],
                      ),
                      maxLines: 1,
                    ),
                    Text(
                      'Kỷ lục: ${streak.best} ngày',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HS.small,
                    ),
                  ],
                ),
              ),
              Text('Tuần này $lit/7', style: HS.label.copyWith(color: kSubtle)),
            ],
          ),
          const SizedBox(height: 14),
          // Mô tả đầy đủ cho trình đọc màn hình; chấm chỉ là hình.
          Semantics(
            label: weekSummaryText(dots),
            excludeSemantics: true,
            child: Row(
              children: [
                for (final d in dots)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          d.label,
                          style: HS.inter.copyWith(
                            fontSize: 12,
                            height: 1,
                            fontWeight:
                                d.isToday ? FontWeight.w700 : FontWeight.w600,
                            color: d.isToday ? kInk : kMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _Dot(dot: d),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final WeekDot dot;
  const _Dot({required this.dot});

  @override
  Widget build(BuildContext context) {
    final d = dot;
    Widget circle = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: d.lit ? kBrandGradient : null,
        color: d.lit
            ? null
            : d.isFuture
                ? Colors.transparent
                : const Color(0xFFEEEAF5),
        border: d.isFuture && !d.lit
            ? Border.all(color: const Color(0xFFD1D5DB), width: 1.5)
            : null,
      ),
      child: d.lit
          ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
          : null,
    );
    if (d.isToday) {
      // Hôm nay: viền tím tách khỏi nền bằng một vòng trắng.
      circle = Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          boxShadow: [BoxShadow(color: kViolet, spreadRadius: 2)],
        ),
        child: circle,
      );
    }
    return SizedBox(height: 34, child: Center(child: circle));
  }
}

// ── Cân nặng 30 ngày ──────────────────────────────────────────────────────────

class HomeWeightCard extends StatefulWidget {
  final List<WeightPoint> points;
  final bool loading;
  final bool weightLogged;

  const HomeWeightCard({
    super.key,
    required this.points,
    required this.loading,
    required this.weightLogged,
  });

  @override
  State<HomeWeightCard> createState() => _HomeWeightCardState();
}

class _HomeWeightCardState extends State<HomeWeightCard> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final last = points.isEmpty ? null : points.last;
    final delta =
        points.length >= 2 ? points.last.kg - points.first.kg : null;
    final summary = last == null
        ? 'Chưa có dữ liệu cân nặng trong 30 ngày qua.'
        : 'Cân nặng gần nhất ${fmtKg(last.kg)} kg.'
            '${delta != null ? ' Thay đổi ${fmtWeightChange(delta)} trong 30 ngày.' : ' Chưa đủ dữ liệu để so sánh.'}';

    final Widget body;
    if (widget.loading) {
      body = const HomeSkel(height: 100, radius: 16);
    } else if (last != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: summary,
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(fmtKg(last.kg), style: HS.bigNumber),
                    const SizedBox(width: 4),
                    Text('kg', style: HS.small),
                    const Spacer(),
                    Flexible(
                      flex: 6,
                      child: Text(
                        delta != null
                            ? '${fmtWeightChange(delta)} / 30 ngày'
                            : 'Chưa đủ dữ liệu để so sánh',
                        textAlign: TextAlign.end,
                        style: HS.label.copyWith(color: kSubtle),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Dưới 4 lần cân thì đường xu hướng không có nghĩa — chỉ hiện số.
                if (points.length >= 4)
                  SizedBox(
                    height: 56,
                    child: CustomPaint(painter: _SparkPainter(points)),
                  ),
              ],
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: 12),
            _WeightInput(
              autofocus: true,
              onDone: () => setState(() => _editing = false),
            ),
          ],
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Chưa có cân nặng trong 30 ngày qua. Ghi cân để theo dõi xu hướng của bạn.',
            style: HS.body.copyWith(color: kSubtle),
          ),
          const SizedBox(height: 12),
          _WeightInput(onDone: () {}),
        ],
      );
    }

    return ConstrainedBox(
      // Chiều cao tối thiểu cố định: loading → dữ liệu không làm nhảy bố cục.
      constraints: const BoxConstraints(minHeight: 190),
      child: NeuCard(
        radius: 24,
        depth: NeuDepth.m,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 32,
              child: Row(
                children: [
                  const HomeCardIcon(icon: Icons.monitor_weight_rounded),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Cân nặng', style: HS.cardTitle)),
                  if (last != null && !widget.weightLogged && !_editing)
                    OverflowBox(
                      maxHeight: 44,
                      child: HomeLinkButton(
                        label: 'Ghi cân hôm nay',
                        chevron: false,
                        onTap: () => setState(() => _editing = true),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            body,
          ],
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<WeightPoint> points;
  _SparkPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final ks = points.map((p) => p.kg);
    final lo = ks.reduce((a, b) => a < b ? a : b);
    final hi = ks.reduce((a, b) => a > b ? a : b);
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    double px(int x) => 6 + x / 29 * (size.width - 12);
    double py(double kg) => 6 + (1 - (kg - lo) / span) * (size.height - 12);

    final line = Path();
    for (var i = 0; i < points.length; i++) {
      final o = Offset(px(points[i].x), py(points[i].kg));
      i == 0 ? line.moveTo(o.dx, o.dy) : line.lineTo(o.dx, o.dy);
    }
    final area = Path.from(line)
      ..lineTo(px(points.last.x), size.height)
      ..lineTo(px(points.first.x), size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kViolet.withValues(alpha: 0.18), kViolet.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = kViolet,
    );
    final end = Offset(px(points.last.x), py(points.last.kg));
    canvas.drawCircle(end, 8, Paint()..color = Colors.white);
    canvas.drawCircle(end, 5, Paint()..color = const Color(0xFFDB2777));
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.points != points;
}

/// Ô nhập cân nặng gọn ngay tại thẻ.
class _WeightInput extends ConsumerStatefulWidget {
  final VoidCallback onDone;
  final bool autofocus;

  const _WeightInput({required this.onDone, this.autofocus = false});

  @override
  ConsumerState<_WeightInput> createState() => _WeightInputState();
}

class _WeightInputState extends ConsumerState<_WeightInput> {
  final _controller = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (value == null || value < 30 || value > 300) {
      AppToast.error(context, 'Cân nặng phải từ 30 đến 300 kg.');
      return;
    }
    setState(() => _saving = true);
    final today = DateTime.now();
    try {
      await ref.read(profileRepositoryProvider).updateWeight(today, value);
      // Hồ sơ (cân nặng hồ sơ có thể đổi), ngày đang xem ở Thống kê, Home
      // (nhiệm vụ cân nặng) và dữ liệu tháng (đường cân nặng).
      ref.read(profileNotifierProvider.notifier).refresh().ignore();
      ref.read(nutritionDayNotifierProvider.notifier).refreshIfSelected(today).ignore();
      ref.invalidate(homeSummaryProvider);
      ref.invalidate(homeDayMapProvider);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      AppToast.success(context, 'Đã lưu cân nặng.');
      _controller.clear();
      widget.onDone();
    } on ApiException catch (e) {
      if (mounted) AppToast.error(context, e.friendlyMessage);
    } catch (_) {
      if (mounted) AppToast.error(context, 'Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFD1D5DB), width: 1.5),
    );
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: _controller,
              autofocus: widget.autofocus,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: HS.inter.copyWith(fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Cân nặng hôm nay (kg)',
                hintStyle: HS.inter.copyWith(fontSize: 15, color: kFaint),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: const BorderSide(color: kViolet, width: 2),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Opacity(
          opacity: _saving ? 0.6 : 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: kBrandGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _saving ? null : _submit,
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Center(
                      child: Text('Lưu',
                          style: HS.baloo
                              .copyWith(fontSize: 15, color: Colors.white)),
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

// ── Tổng kết tuần (Chủ nhật & Thứ Hai) ────────────────────────────────────────

class HomeWeeklySummaryCard extends StatelessWidget {
  final WeeklySummary data;
  final VoidCallback onOpen;

  const HomeWeeklySummaryCard({super.key, required this.data, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pct = data.proteinChangePct;
    final target = data.targetKcal;
    final protein = pct == null
        ? null
        : pct.abs() < 3
            ? 'Đạm giữ ổn định so với tuần trước'
            : 'Đạm ${pct > 0 ? 'tăng' : 'giảm'} ${pct.abs()}% so với tuần trước';
    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      depth: NeuDepth.m,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const HomeCardIcon(icon: Icons.insights_rounded),
              const SizedBox(width: 10),
              Expanded(child: Text('Tổng kết tuần qua', style: HS.cardTitle)),
            ],
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: HS.body.copyWith(color: kInk),
              children: [
                TextSpan(
                  text: fmtInt(data.avgKcal),
                  style: HS.baloo.copyWith(fontSize: 20),
                ),
                TextSpan(
                  text: ' kcal/ngày'
                      '${target != null ? ' · mục tiêu ${fmtInt(target)}' : ''}',
                ),
              ],
            ),
          ),
          if (target != null && target > 0) ...[
            const SizedBox(height: 6),
            HomeBar(
              ratio: data.avgKcal / target,
              height: 6,
              gradient: const LinearGradient(
                colors: [Color(0xFFA78BFA), kViolet],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text('• Đã ghi ${data.loggedDays}/7 ngày',
              style: HS.body.copyWith(color: kSubtle)),
          if (protein != null)
            Text('• $protein', style: HS.body.copyWith(color: kSubtle)),
          Align(
            alignment: Alignment.centerRight,
            child: HomeLinkButton(label: 'Xem chi tiết', onTap: onOpen),
          ),
        ],
      ),
    );
  }
}
