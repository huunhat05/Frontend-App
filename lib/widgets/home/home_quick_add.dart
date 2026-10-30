import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/api_response.dart';
import '../../data/models/home_summary.dart';
import '../../data/models/meal_entry.dart';
import '../../providers/home_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/nutrition_provider.dart';
import '../../utils/meal_save_operation.dart';
import '../app_toast.dart';
import '../neu/neu.dart';
import 'home_logic.dart';
import 'home_style.dart';

// Thẻ "Ghi nhanh": món hay ăn (GET /meals/frequent) — chạm 1 lần là thêm vào
// bữa đang chọn, không cần chụp ảnh, không tốn lượt AI. Khẩu phần lấy theo
// lần ghi gần nhất của món.

/// "1 tô · 450 kcal" — bỏ phần khẩu phần khi thiếu.
String _portionText(FrequentFood f) {
  final q = f.quantity != null && f.unit != null && f.unit!.isNotEmpty
      ? '${fmtInt(f.quantity!)} ${f.unit} · '
      : '';
  return '$q${fmtInt(f.calories)} kcal';
}

String _mealName(MealType t) => kMealLabel[t]!.toLowerCase();

class HomeQuickAddCard extends ConsumerStatefulWidget {
  final HomeToday today;

  const HomeQuickAddCard({super.key, required this.today});

  @override
  ConsumerState<HomeQuickAddCard> createState() => _HomeQuickAddCardState();
}

class _HomeQuickAddCardState extends ConsumerState<HomeQuickAddCard> {
  late MealType _meal =
      nextMeal(widget.today.loggedMealTypes, DateTime.now().hour) ??
          MealType.snack;
  String? _pendingName;
  MealSaveOperation _operation = MealSaveOperation();

  Future<void> _add(FrequentFood food) async {
    if (_pendingName != null) return; // Một món một lúc: tránh chạm đúp.
    final meal = _meal;
    final today = DateTime.now();
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    setState(() => _pendingName = food.name);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      await _operation.save(
        payload: {'session': generation, 'date': '${today.year}-${today.month}-${today.day}',
          'meal': meal.apiValue, 'item': food.toInput().toJson()},
        write: (key) async {
          await repo.addMealItems(date: today, mealType: meal,
            source: 'QUICK_ADD', items: [food.toInput()], idempotencyKey: key);
        },
      );
      _operation = MealSaveOperation();
      if (!mounted || !storage.isCurrentSession(generation)) return;
      AppToast.success(context, 'Đã thêm ${food.name} vào ${_mealName(meal)}');
      // Tab Thống kê đang xem hôm nay thì tải lại; Home (+ chi tiết hôm nay,
      // món quen) tải lại theo homeSummaryProvider.
      ref.read(nutritionDayNotifierProvider.notifier).refreshIfSelected(today).ignore();
      ref.invalidate(homeSummaryProvider);
      ref.invalidate(homeDayMapProvider);
      ref.invalidate(nutritionMonthProvider);
    } on ApiException catch (e) {
      if (mounted) AppToast.error(context, e.friendlyMessage);
    } catch (_) {
      if (mounted) AppToast.error(context, 'Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _pendingName = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(frequentFoodsProvider);
    // Backend cũ chưa có endpoint → ẩn hẳn thẻ thay vì hiện lỗi.
    if (async.hasError && !async.hasValue) return const SizedBox.shrink();
    final foods = async.valueOrNull;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: NeuCard(
        depth: NeuDepth.m,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const HomeCardIcon(icon: Icons.bolt_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Ghi nhanh món quen', style: HS.cardTitle),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Chạm 1 lần để thêm, không tốn lượt chụp AI.',
                style: HS.small.copyWith(color: kSubtle)),
            const SizedBox(height: 14),
            _MealPicker(
              value: _meal,
              onChanged: (m) => setState(() => _meal = m),
            ),
            const SizedBox(height: 12),
            if (foods == null)
              _grid([for (var i = 0; i < 4; i++) const HomeSkel(height: 60, radius: 18)])
            else if (foods.isEmpty)
              Text(
                'Món bạn ghi từ 2 lần trở lên sẽ hiện ở đây để thêm nhanh.',
                style: HS.body.copyWith(color: kSubtle),
              )
            else
              _grid([
                for (final f in foods)
                  _FoodTile(
                    food: f,
                    mealName: _mealName(_meal),
                    pending: _pendingName == f.name,
                    disabled: _pendingName != null,
                    onTap: () => _add(f),
                  ),
              ]),
          ],
        ),
      ),
    );
  }

  /// Lưới tự chia cột: mỗi ô rộng tối thiểu 136, cách nhau 8.
  Widget _grid(List<Widget> children) {
    return LayoutBuilder(builder: (context, c) {
      final cols = ((c.maxWidth + 8) / (136 + 8)).floor().clamp(1, 6);
      final w = (c.maxWidth - 8 * (cols - 1)) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}

/// Chọn bữa sẽ thêm vào (mặc định bữa tiếp theo). Mỗi nút cao 44, cách 8.
class _MealPicker extends StatelessWidget {
  final MealType value;
  final ValueChanged<MealType> onChanged;

  const _MealPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final t in MealType.values) ...[
          if (t != MealType.breakfast) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              inMutuallyExclusiveGroup: true,
              checked: t == value,
              button: true,
              label: 'Thêm vào ${_mealName(t)}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onChanged(t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t == value ? kViolet : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: t == value
                        ? null
                        : Border.all(color: const Color(0xFFE5E1EE), width: 1.5),
                    boxShadow: t == value
                        ? [
                            BoxShadow(
                              color: kViolet.withValues(alpha: 0.25),
                              offset: const Offset(0, 2),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    kMealShort[t]!,
                    style: HS.inter.copyWith(
                      fontSize: 14,
                      fontWeight: t == value ? FontWeight.w700 : FontWeight.w600,
                      color: t == value ? Colors.white : kSubtle,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FoodTile extends StatelessWidget {
  final FrequentFood food;
  final String mealName;
  final bool pending;
  final bool disabled;
  final VoidCallback onTap;

  const _FoodTile({
    required this.food,
    required this.mealName,
    required this.pending,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFEEEAF5)),
    );
    return Semantics(
      button: true,
      enabled: !disabled,
      label: 'Thêm ${food.name}, ${_portionText(food)}, vào $mealName',
      excludeSemantics: true,
      child: Opacity(
        opacity: disabled && !pending ? 0.6 : 1,
        child: Material(
          color: Colors.white,
          shape: shape,
          elevation: 0,
          shadowColor: kViolet.withValues(alpha: 0.1),
          child: InkWell(
            customBorder: shape,
            onTap: disabled ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            food.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HS.inter.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _portionText(food),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HS.inter.copyWith(
                              fontSize: 12.5,
                              color: kSubtle,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kViolet.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: pending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.2, color: kViolet),
                            )
                          : const Icon(Icons.add_rounded,
                              size: 22, color: kViolet),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
