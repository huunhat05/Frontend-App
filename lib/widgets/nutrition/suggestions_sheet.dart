import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../data/models/suggestion.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/nutrition_actions.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/meal_save_operation.dart';
import '../../providers/subscription_provider.dart';
import '../pro/paywall_sheet.dart';
import '../neu/neu.dart';
import '../app_toast.dart';

import 'suggestions/suggestions_cards.dart';
import 'suggestions/suggestions_meal_picker.dart';
import 'suggestions/suggestions_states.dart';
import 'suggestions/suggestions_style.dart';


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
      final result = await ref.read(nutritionActionsProvider).getSuggestions(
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
          message: AppMessages.genericError,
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
      final actions = ref.read(nutritionActionsProvider);
      await _addOperation.save(
        payload: {'session': generation, 'date': widget.date.toIso8601String(),
          'mealType': mealType.apiValue, 'item': s.toInput().toJson()},
        write: (key) async {
          await actions.addMealItems(date: widget.date, mealType: mealType,
            items: [s.toInput()], idempotencyKey: key);
        },
        refresh: () async {
          if (!mounted || !storage.isCurrentSession(generation)) return;
          await actions.refreshAfterChange(widget.date);
        },
      );
      _addOperation = MealSaveOperation();
      if (!mounted || !storage.isCurrentSession(generation)) return;
      setState(() => _addedNames.add(s.name));
      AppToast.success(context, AppMessages.addedSuggestionToDiary(s.name));
    } on ApiException catch (e) {
      _showSnack(e.friendlyMessage);
    } catch (_) {
      _showSnack(AppMessages.genericError);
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
          colors: [AppColors.suggestionsGradientTop, Colors.white],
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
                        color: AppColors.sheetBorder,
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
                            colors: [AppColors.violet400, AppColors.indigo400],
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
                                  color: kSuggestionsInk),
                            ),
                            Text(
                              'AI gợi ý cho $_dayLabel',
                              style: GoogleFonts.inter(fontSize: 12, color: kSuggestionsMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SuggestionsMealPicker(
                    selected: _selectedMealType,
                    logged: _result?.loggedMealTypes ?? const <MealType>{},
                    onSelect: _selectMealType,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.sheetDivider),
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
        return const SuggestionsLoadingSkeleton();
      case _LoadStatus.error:
        return _buildError();
      case _LoadStatus.loaded:
        return _buildLoaded();
    }
  }

  Widget _buildError() {
    final code = _error?.code;
    if (code == 'profile_incomplete') {
      return SuggestionsMessageBlock(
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
      return SuggestionsMessageBlock(
        icon: Icons.hourglass_bottom_rounded,
        message: '${_error!.friendlyMessage}.\nLượt mới có lúc 0h, hoặc nâng cấp Pro để gợi ý thêm ngay.',
        actionLabel: 'Nâng cấp Pro',
        onAction: () => showPaywall(context, PaywallReason.suggestionLimit),
      );
    }
    return SuggestionsMessageBlock(
      icon: Icons.cloud_off_rounded,
      message: _error?.friendlyMessage ?? AppMessages.genericError,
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
                color: AppColors.sheetTint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.lightbulb_rounded, size: 18, color: AppColors.violet500),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      result.summary,
                      style: GoogleFonts.inter(
                          fontSize: 13, color: AppColors.plumBody, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const SuggestionsSectionTitle('CÒN THIẾU TRONG NGÀY'),
          const SizedBox(height: 8),
          _buildRemainingRow(result.remaining),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: SuggestionsSectionTitle('MÓN GỢI Ý')),
              if (result.suggestions.isNotEmpty)
                Text('${result.suggestions.length} món',
                    style: GoogleFonts.inter(fontSize: 12, color: kSuggestionsMuted)),
            ],
          ),
          const SizedBox(height: 10),
          if (result.suggestions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 36, color: AppColors.green600),
                    const SizedBox(height: 8),
                    Text(
                      'Không cần ăn thêm cho bữa này',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: kSuggestionsInk),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final s in result.suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SuggestionsCard(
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
                const Icon(Icons.refresh_rounded, size: 19, color: AppColors.violetInk),
                const SizedBox(width: 6),
                Text('Gợi ý khác', style: NeuText.button16Ink.copyWith(fontSize: 15)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Còn ${result.remainingToday} lượt gợi ý AI hôm nay',
              style: GoogleFonts.inter(fontSize: 11.5, color: kSuggestionsMuted),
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
            child: SuggestionsMacroTile(
                label: 'Calo',
                value: f0(r.calories),
                unit: 'kcal',
                color: AppColors.gradientEnd,
                bg: AppColors.tipVioletBg)),
        const SizedBox(width: 8),
        Expanded(
            child: SuggestionsMacroTile(
                label: 'Đạm',
                value: f0(r.proteinG),
                unit: 'g',
                color: AppColors.amber600,
                bg: AppColors.tipOrangeBg)),
        const SizedBox(width: 8),
        Expanded(
            child: SuggestionsMacroTile(
                label: 'Béo',
                value: f0(r.fatG),
                unit: 'g',
                color: AppColors.yellow600,
                bg: AppColors.tipYellowBg)),
        const SizedBox(width: 8),
        Expanded(
            child: SuggestionsMacroTile(
                label: 'Bột',
                value: f0(r.carbsG),
                unit: 'g',
                color: AppColors.green600,
                bg: AppColors.tipGreenBg)),
      ],
    );
  }
}
