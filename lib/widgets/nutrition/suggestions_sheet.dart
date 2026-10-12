import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../data/models/suggestion.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/subscription_provider.dart';
import '../pro/paywall_sheet.dart';
import '../neu/neu.dart';
import '../../utils/responsive.dart';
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
    isScrollControlled: true,
    constraints: sheetConstraints(context),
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
    if (mealType == null || _addingAny) return;
    setState(() => _addingAny = true);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      await repo.addMealItems(
        date: widget.date,
        mealType: mealType,
        items: [s.toInput()],
      );
      await ref
          .read(nutritionDayNotifierProvider.notifier)
          .refreshIfSelected(widget.date);
      if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Gợi ý món còn thiếu',
                style: GoogleFonts.baloo2(fontSize: 18, fontWeight: FontWeight.w700, color: _kInk),
              ),
              const SizedBox(height: 14),
              _buildMealTypeSelector(),
              const SizedBox(height: 14),
              Flexible(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMealTypeSelector() {
    const types = MealType.values;
    final logged = _result?.loggedMealTypes ?? const <MealType>{};
    // Màn hẹp không đủ chỗ cho 4 chip → cuộn ngang. Clip.none để bóng neu của
    // chip không bị cắt và chip trượt tràn ra sát mép sheet.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < types.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == types.length - 1 ? 0 : 8),
              child: NeuChip(
                selected: types[i] == _selectedMealType,
                onTap: () => _selectMealType(types[i]),
                // Bữa đã ghi có dấu tick → biết ngay bữa nào còn trống.
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (logged.contains(types[i])) ...[
                      const Icon(Icons.check_circle_rounded,
                          size: 14, color: Color(0xFF16A34A)),
                      const SizedBox(width: 4),
                    ],
                    Text(_kMealTypeName[types[i]]!, style: NeuText.chip12Ink),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _LoadStatus.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator(color: Color(0xFFA78BFA))),
        );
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
          Text(
            result.summary,
            style: GoogleFonts.inter(fontSize: 13, color: _kInk, height: 1.4),
          ),
          const SizedBox(height: 12),
          _buildRemainingRow(result.remaining),
          const SizedBox(height: 16),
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
            ...result.suggestions.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SuggestionCard(
                  suggestion: s,
                  added: _addedNames.contains(s.name),
                  loading: _addingAny,
                  onAdd: () => _addSuggestion(s),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: NeuButton(
                  onPressed: () => _load(refresh: true),
                  tone: NeuTones.secondaryButton,
                  height: 48,
                  child: Text('Gợi ý khác', style: NeuText.button16Ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Còn ${result.remainingToday} lượt gợi ý AI hôm nay',
              style: GoogleFonts.inter(fontSize: 11, color: _kMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemainingRow(SuggestionRemaining r) {
    return NeuCard(
      radius: 18,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          _RemainingChip(label: 'Calo', value: '${r.calories.toStringAsFixed(0)} kcal'),
          _RemainingChip(label: 'Đạm', value: '${r.proteinG.toStringAsFixed(0)}g'),
          _RemainingChip(label: 'Béo', value: '${r.fatG.toStringAsFixed(0)}g'),
          _RemainingChip(label: 'Bột', value: '${r.carbsG.toStringAsFixed(0)}g'),
        ],
      ),
    );
  }
}

class _RemainingChip extends StatelessWidget {
  final String label;
  final String value;
  const _RemainingChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: _kInk)),
        Text('còn thiếu · $label', style: GoogleFonts.inter(fontSize: 10, color: _kMuted)),
      ],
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
    return NeuCard.listItem(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.name,
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: _kInk),
                ),
              ),
              Text(
                '${s.calories.toStringAsFixed(0)} kcal',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: _kInk),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              if (qtyStr.isNotEmpty) qtyStr,
              'P ${s.proteinG.toStringAsFixed(0)}g · F ${s.fatG.toStringAsFixed(0)}g · C ${s.carbsG.toStringAsFixed(0)}g',
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 11.5, color: _kMuted),
          ),
          if (s.reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              s.reason,
              style: GoogleFonts.inter(fontSize: 12, fontStyle: FontStyle.italic, color: _kInk),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: NeuButton(
              onPressed: added ? null : onAdd,
              loading: loading && !added,
              tone: added ? NeuTones.success : NeuTones.violetPink,
              height: 42,
              child: Text(
                added ? 'Đã thêm' : 'Thêm vào nhật ký',
                style: NeuText.button16Ink.copyWith(fontSize: 14),
              ),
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
