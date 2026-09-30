import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../providers/nutrition_provider.dart';
import '../neu/neu.dart';
import '../../utils/responsive.dart';

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Mở bottom sheet thêm món (nếu [existingItem] null) hoặc sửa/xoá món (nếu có).
/// Refresh ngày đang chọn được thực hiện bên trong [NutritionDayNotifier] sau
/// mỗi thao tác thành công.
Future<void> showMealItemFormSheet(
  BuildContext context, {
  required MealEntry meal,
  required DateTime selectedDate,
  MealItem? existingItem,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: sheetConstraints(context),
    backgroundColor: Colors.transparent,
    builder: (_) => MealItemFormSheet(
      meal: meal,
      selectedDate: selectedDate,
      existingItem: existingItem,
    ),
  );
}

class MealItemFormSheet extends ConsumerStatefulWidget {
  final MealEntry meal;
  final DateTime selectedDate;
  final MealItem? existingItem;

  const MealItemFormSheet({
    super.key,
    required this.meal,
    required this.selectedDate,
    this.existingItem,
  });

  @override
  ConsumerState<MealItemFormSheet> createState() => _MealItemFormSheetState();
}

class _MealItemFormSheetState extends ConsumerState<MealItemFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();

  bool _saving = false;
  bool _deleting = false;

  bool get _isEdit => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existingItem;
    if (item != null) {
      _nameCtrl.text = item.name;
      if (item.quantity != null) _quantityCtrl.text = _fmtNum(item.quantity!);
      _unitCtrl.text = item.unit ?? '';
      _caloriesCtrl.text = _fmtNum(item.calories);
      _proteinCtrl.text = _fmtNum(item.proteinG);
      _fatCtrl.text = _fmtNum(item.fatG);
      _carbsCtrl.text = _fmtNum(item.carbsG);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _quantityCtrl.dispose();
    _unitCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _fatCtrl.dispose();
    _carbsCtrl.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _submit() async {
    if (_saving || _deleting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final quantityText = _quantityCtrl.text.trim().replaceAll(',', '.');
      final unitText = _unitCtrl.text.trim();
      final input = MealItemInput(
        name: _nameCtrl.text.trim(),
        quantity: quantityText.isEmpty ? null : double.parse(quantityText),
        unit: unitText.isEmpty ? null : unitText,
        calories: double.parse(_caloriesCtrl.text.trim().replaceAll(',', '.')),
        proteinG: double.parse(_proteinCtrl.text.trim().replaceAll(',', '.')),
        fatG: double.parse(_fatCtrl.text.trim().replaceAll(',', '.')),
        carbsG: double.parse(_carbsCtrl.text.trim().replaceAll(',', '.')),
      );
      final notifier = ref.read(nutritionDayNotifierProvider.notifier);
      if (_isEdit) {
        await notifier.updateMealItem(
          mealId: widget.meal.id!,
          itemId: widget.existingItem!.id,
          item: input,
        );
      } else {
        String? eatenTime;
        final isToday = _isSameDay(widget.selectedDate, DateTime.now());
        if (widget.meal.time == null && isToday) {
          eatenTime = DateFormat('HH:mm').format(DateTime.now());
        }
        await notifier.addMealItem(
          mealType: widget.meal.type,
          eatenTime: eatenTime,
          item: input,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      _showError(e.friendlyMessage);
    } catch (_) {
      _showError('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (_saving || _deleting) return;
    setState(() => _deleting = true);
    try {
      await ref.read(nutritionDayNotifierProvider.notifier).deleteMealItem(
            mealId: widget.meal.id!,
            itemId: widget.existingItem!.id,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      _showError(e.friendlyMessage);
    } catch (_) {
      _showError('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
                    _isEdit
                        ? 'Sửa món · ${widget.meal.name}'
                        : 'Thêm món · ${widget.meal.name}',
                    style: GoogleFonts.baloo2(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const _Label('Tên món'),
                  const SizedBox(height: 6),
                  NeuTextField(
                    hint: 'Phở bò',
                    controller: _nameCtrl,
                    main: true,
                    textInputAction: TextInputAction.next,
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Bắt buộc';
                      if (t.length > 150) return 'Tối đa 150 ký tự';
                      return null;
                    },
                    style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                    hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Số lượng'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '1',
                              controller: _quantityCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                final n = double.tryParse(t.replaceAll(',', '.'));
                                if (n == null) return 'Không hợp lệ';
                                if (n <= 0 || n > 10000) return '0 < x ≤ 10000';
                                return null;
                              },
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Đơn vị'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: 'tô, đĩa, ly...',
                              controller: _unitCtrl,
                              main: true,
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.length > 20) return 'Tối đa 20 ký tự';
                                return null;
                              },
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Calo (kcal)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '450',
                              controller: _caloriesCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 5000),
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Protein (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '25',
                              controller: _proteinCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Chất béo (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '12',
                              controller: _fatCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Tinh bột (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '60',
                              controller: _carbsCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              textInputAction: TextInputAction.done,
                              validator: (v) => _macroValidator(v, 1000),
                              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  NeuButton(
                    onPressed: _submit,
                    loading: _saving,
                    tone: NeuTones.violetPink,
                    height: 52,
                    child: Text(_isEdit ? 'Lưu thay đổi' : 'Thêm món', style: NeuText.button16Ink),
                  ),
                  if (_isEdit) ...[
                    const SizedBox(height: 10),
                    NeuButton(
                      onPressed: _delete,
                      loading: _deleting,
                      tone: NeuTones.error,
                      height: 48,
                      child: Text('Xoá món', style: NeuText.button16Ink),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _macroValidator(String? v, double max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Bắt buộc';
    final n = double.tryParse(t.replaceAll(',', '.'));
    if (n == null) return 'Không hợp lệ';
    if (n < 0 || n > max) return '0 – ${max.toStringAsFixed(0)}';
    return null;
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF4B5563),
      ),
    );
  }
}
