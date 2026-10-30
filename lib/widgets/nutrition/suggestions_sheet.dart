import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../data/models/suggestion.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../utils/meal_save_operation.dart';
import '../../providers/subscription_provider.dart';
import '../pro/paywall_sheet.dart';
import '../neu/neu.dart';
import '../app_toast.dart';

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

const _kMealTypeName = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

/// Mở bottom sheet "Gợi ý món còn thiếu" (GET /nutrition/suggestions) cho
/// ngày [date]. Refresh dữ liệu ngày đang chọn (qua [NutritionDayNotifier])
/// được thực hiện bên trong sau mỗi lần "Thêm vào nhật ký" thành công.
Future<void> showSuggestionsSheet(BuildContext context, {required DateTime date}) {
  return showModalBottomSheet<void>(
    context: context,
    // Root navigator: phủ cả thanh nav và để ReviewPromptHost biết có sheet.
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => SuggestionsSheet(date: date),
  );
}

class SuggestionsSheet extends ConsumerStatefulWidget {
  final DateTime date;
  const SuggestionsSheet({super.key, required this.date});

  @override
  ConsumerState<SuggestionsSheet> createState() => _SuggestionsSheetState();
}

enum _LoadStatus { loading, error, loaded }

class _SuggestionsSheetState extends ConsumerState<SuggestionsSheet> {
  _LoadStatus _status = _LoadStatus.loading;
  ApiException? _error;
  SuggestionsResult? _result;
  MealType? _selectedMealType;
  final Set<String> _addedNames = {};
  bool _addingAny = false;
  MealSaveOperation _addOperation = MealSaveOperation();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() => _status = _LoadStatus.loading);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      final result = await repo.getSuggestions(
        date: widget.date,
        mealType: _selectedMealType,
        refresh: refresh,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _selectedMealType = result.mealType ?? _selectedMealType;
        _status = _LoadStatus.loaded;
        _addedNames.clear();
      });
      if (!result.cached) ref.read(entitlementsProvider.notifier).refresh();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _status = _LoadStatus.error;
      });
      if (e.code == 'ai_suggestion_limit_exceeded') {
        ref.read(entitlementsProvider.notifier).markExhausted(AiFeature.suggestion);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = const ApiException(
          code: 'unknown_error',
          message: 'Có lỗi xảy ra, vui lòng thử lại.',
        );
        _status = _LoadStatus.error;
      });
    }
  }

  Future<void> _selectMealType(MealType type) async {
    if (type == _selectedMealType) return;
    setState(() => _selectedMealType = type);
    await _load();
  }

  Future<void> _addSuggestion(NutritionSuggestion s) async {
    final mealType = _selectedMealType;
    if (mealType == null || _addingAny || _addedNames.contains(s.name)) return;
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    setState(() => _addingAny = true);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      await _addOperation.save(
        payload: {'session': generation, 'date': widget.date.toIso8601String(),
          'mealType': mealType.apiValue, 'item': s.toInput().toJson()},
        write: (key) async {
          await repo.addMealItems(date: widget.date, mealType: mealType,
            items: [s.toInput()], idempotencyKey: key);
        },
        refresh: () async {
          if (!mounted || !storage.isCurrentSession(generation)) return;
          ref.invalidate(homeSummaryProvider);
          ref.invalidate(homeDayMapProvider);
          ref.invalidate(nutritionMonthProvider);
          await ref.read(nutritionDayNotifierProvider.notifier).refreshIfSelected(widget.date);
        },
      );
      _addOperation = MealSaveOperation();
      if (!mounted || !storage.isCurrentSession(generation)) return;
      setState(() => _addedNames.add(s.name));
      AppToast.success(context, 'Đã thêm "${s.name}" vào nhật ký');
    } on ApiException catch (e) {
      _showSnack(e.friendlyMessage);
    } catch (_) {
      _showSnack('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _addingAny = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.error(context, message);
  }

  static const _weekdays = [
    'Chủ nhật', 'Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7',
  ];

  String get _dayLabel {
    final d = widget.date;
    return '${_weekdays[d.weekday % 7]}, '
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7F3FD), Colors.white],
          stops: [0, 0.2],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDD6EA),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
                          ),
                        ),
                        child: const Icon(Icons.restaurant_menu_rounded,
                            size: 21, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gợi ý món còn thiếu',
                              style: GoogleFonts.baloo2(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  color: _kInk),
                            ),
                            Text(
                              'AI gợi ý cho $_dayLabel',
                              style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _MealPicker(
                    selected: _selectedMealType,
                    logged: _result?.loggedMealTypes ?? const <MealType>{},
                    onSelect: _selectMealType,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFEFEAF6)),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _LoadStatus.loading:
        return const _LoadingSkeleton();
      case _LoadStatus.error:
        return _buildError();
      case _LoadStatus.loaded:
        return _buildLoaded();
    }
  }

  Widget _buildError() {
    final code = _error?.code;
    if (code == 'profile_incomplete') {
      return _MessageBlock(
        icon: Icons.person_outline_rounded,
        message: _error!.friendlyMessage,
        actionLabel: 'Hoàn thiện hồ sơ',
        onAction: () {
          Navigator.of(context).pop();
          context.push(AppRoutes.profileEdit);
        },
      );
    }
    if (code == 'ai_suggestion_limit_exceeded') {
      return _MessageBlock(
        icon: Icons.hourglass_bottom_rounded,
        message: '${_error!.friendlyMessage}.\nLượt mới có lúc 0h, hoặc nâng cấp Pro để gợi ý thêm ngay.',
        actionLabel: 'Nâng cấp Pro',
        onAction: () => showPaywall(context, PaywallReason.suggestionLimit),
      );
    }
    return _MessageBlock(
      icon: Icons.cloud_off_rounded,
      message: _error?.friendlyMessage ?? 'Có lỗi xảy ra, vui lòng thử lại.',
      actionLabel: 'Thử lại',
      onAction: () => _load(),
    );
  }

  Widget _buildLoaded() {
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (result.summary.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F0FD),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.lightbulb_rounded, size: 18, color: Color(0xFF8B5CF6)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      result.summary,
                      style: GoogleFonts.inter(
                          fontSize: 13, color: const Color(0xFF3F3A52), height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const _SectionTitle('CÒN THIẾU TRONG NGÀY'),
          const SizedBox(height: 8),
          _buildRemainingRow(result.remaining),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: _SectionTitle('MÓN GỢI Ý')),
              if (result.suggestions.isNotEmpty)
                Text('${result.suggestions.length} món',
                    style: GoogleFonts.inter(fontSize: 12, color: _kMuted)),
            ],
          ),
          const SizedBox(height: 10),
          if (result.suggestions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 36, color: Color(0xFF16A34A)),
                    const SizedBox(height: 8),
                    Text(
                      'Không cần ăn thêm cho bữa này',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: _kInk),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final s in result.suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SuggestionCard(
                  suggestion: s,
                  added: _addedNames.contains(s.name),
                  loading: _addingAny,
                  onAdd: () => _addSuggestion(s),
                ),
              ),
          const SizedBox(height: 6),
          NeuButton(
            onPressed: () => _load(refresh: true),
            tone: NeuTones.secondaryButton,
            height: 48,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.refresh_rounded, size: 19, color: Color(0xFF5826A8)),
                const SizedBox(width: 6),
                Text('Gợi ý khác', style: NeuText.button16Ink.copyWith(fontSize: 15)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Còn ${result.remainingToday} lượt gợi ý AI hôm nay',
              style: GoogleFonts.inter(fontSize: 11.5, color: _kMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemainingRow(SuggestionRemaining r) {
    String f0(double v) => v.toStringAsFixed(0);
    return Row(
      children: [
        Expanded(
            child: _MacroTile(
                label: 'Calo',
                value: f0(r.calories),
                unit: 'kcal',
                color: const Color(0xFF7C3AED),
                bg: const Color(0xFFF1EAFE))),
        const SizedBox(width: 8),
        Expanded(
            child: _MacroTile(
                label: 'Đạm',
                value: f0(r.proteinG),
                unit: 'g',
                color: const Color(0xFFD97706),
                bg: const Color(0xFFFEF3E2))),
        const SizedBox(width: 8),
        Expanded(
            child: _MacroTile(
                label: 'Béo',
                value: f0(r.fatG),
                unit: 'g',
                color: const Color(0xFFCA8A04),
                bg: const Color(0xFFFEF9DC))),
        const SizedBox(width: 8),
        Expanded(
            child: _MacroTile(
                label: 'Bột',
                value: f0(r.carbsG),
                unit: 'g',
                color: const Color(0xFF16A34A),
                bg: const Color(0xFFE8F8EE))),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.inter(
            fontSize: 12, fontWeight: FontWeight.w700, color: _kMuted, letterSpacing: 0.2),
      );
}

/// Chọn bữa: rãnh lõm 4 ô bằng nhau + thumb tím trượt; bữa đã ghi có chấm xanh.
class _MealPicker extends StatelessWidget {
  final MealType? selected;
  final Set<MealType> logged;
  final ValueChanged<MealType> onSelect;

  const _MealPicker({required this.selected, required this.logged, required this.onSelect});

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
                            colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x596D28D9),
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
                    color: on ? Colors.white : const Color(0xFF4B4560),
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
                    color: on ? const Color(0xFFA7F3D0) : const Color(0xFF16A34A),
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

class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();

  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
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
                        color: const Color(0xFFF1ECF8),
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

class _MacroTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final Color bg;

  const _MacroTile({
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
                    fontSize: 15, fontWeight: FontWeight.w800, height: 1.2, color: _kInk),
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: GoogleFonts.inter(
                        fontSize: 10.5, fontWeight: FontWeight.w600, color: _kMuted),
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

class _MacroPill extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _MacroPill({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F1F8),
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
                fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF4B4560)),
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final NutritionSuggestion suggestion;
  final bool added;
  final bool loading;
  final VoidCallback onAdd;

  const _SuggestionCard({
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
                          fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35, color: _kInk),
                    ),
                    if (qtyStr.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(qtyStr, style: GoogleFonts.inter(fontSize: 12, color: _kMuted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1EAFE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${s.calories.toStringAsFixed(0)} kcal',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF6D28D9)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MacroPill(label: 'Đạm', value: s.proteinG, color: const Color(0xFFD97706)),
              _MacroPill(label: 'Béo', value: s.fatG, color: const Color(0xFFEAB308)),
              _MacroPill(label: 'Bột', value: s.carbsG, color: const Color(0xFF16A34A)),
            ],
          ),
          if (s.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.reason,
              style: GoogleFonts.inter(
                  fontSize: 12.5, height: 1.45, color: const Color(0xFF57506A)),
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

class _MessageBlock extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageBlock({required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: const Color(0xFF9CA3AF)),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: _kInk),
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
