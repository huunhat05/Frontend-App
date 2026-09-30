import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/health_profile.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';

/// Chế độ hiển thị của form — cùng 1 form dùng cho 2 nơi:
/// - [setup]: bắt buộc sau login+onboarding khi hồ sơ chưa `completed`.
/// - [edit]: mở từ tab Profile, điền sẵn dữ liệu hiện có.
enum ProfileFormMode { setup, edit }

class ProfileFormScreen extends ConsumerStatefulWidget {
  final ProfileFormMode mode;

  const ProfileFormScreen({super.key, required this.mode});

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _targetWeightCtrl = TextEditingController();

  DateTime? _dob;
  Gender? _gender;
  ActivityLevel? _activity;
  Goal? _goal;

  String? _dobError;
  String? _genderError;
  String? _activityError;
  String? _goalError;

  bool _saving = false;
  NutritionTargets? _savedTargets;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileNotifierProvider).valueOrNull;
    if (profile != null) {
      _fullNameCtrl.text = profile.fullName ?? '';
      if (profile.dob != null) _dob = DateTime.tryParse(profile.dob!);
      _gender = profile.gender;
      if (profile.heightCm != null) {
        _heightCtrl.text = _fmtNum(profile.heightCm!);
      }
      if (profile.weightKg != null) {
        _weightCtrl.text = _fmtNum(profile.weightKg!);
      }
      _activity = profile.activityLevel;
      _goal = profile.goal;
      if (profile.targetWeightKg != null) {
        _targetWeightCtrl.text = _fmtNum(profile.targetWeightKg!);
      }
    }
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _targetWeightCtrl.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  String? _validateDobAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    if (age < 13 || age > 100) return 'Tuổi phải từ 13 đến 100';
    return null;
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 100, now.month, now.day);
    final lastDate = DateTime(now.year - 13, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Chọn ngày sinh',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
    );
    if (picked != null) {
      setState(() {
        _dob = picked;
        _dobError = _validateDobAge(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final formValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _dobError = _dob == null ? 'Vui lòng chọn ngày sinh' : _validateDobAge(_dob!);
      _genderError = _gender == null ? 'Vui lòng chọn giới tính' : null;
      _activityError = _activity == null ? 'Vui lòng chọn mức vận động' : null;
      _goalError = _goal == null ? 'Vui lòng chọn mục tiêu' : null;
    });
    if (!formValid ||
        _dobError != null ||
        _genderError != null ||
        _activityError != null ||
        _goalError != null) {
      return;
    }

    setState(() => _saving = true);
    try {
      final targetWeightText = _targetWeightCtrl.text.trim();
      final input = ProfileUpdateInput(
        fullName: _fullNameCtrl.text.trim().isEmpty
            ? null
            : _fullNameCtrl.text.trim(),
        dob: DateFormat('yyyy-MM-dd').format(_dob!),
        gender: _gender!,
        heightCm: double.parse(_heightCtrl.text.trim()),
        weightKg: double.parse(_weightCtrl.text.trim()),
        activityLevel: _activity!,
        goal: _goal!,
        targetWeightKg:
            targetWeightText.isEmpty ? null : double.parse(targetWeightText),
      );
      final updated =
          await ref.read(profileNotifierProvider.notifier).save(input);
      if (!mounted) return;
      setState(() => _savedTargets = updated.targets);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.friendlyMessage), backgroundColor: Colors.redAccent),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Có lỗi xảy ra, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.mode == ProfileFormMode.setup;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: !isSetup,
        title: Text(
          isSetup ? 'Hoàn thiện hồ sơ' : 'Chỉnh sửa hồ sơ',
          style: GoogleFonts.baloo2(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
      ),
      body: SafeArea(
        // Màn rộng: form/kết quả căn giữa, tối đa 560px (mobile không đổi).
        child: MaxWidthBox(
          maxWidth: 560,
          child: _savedTargets != null
            ? _ResultView(
                targets: _savedTargets!,
                mode: widget.mode,
                onContinue: () {
                  if (isSetup) {
                    context.go(AppRoutes.mainHome);
                  } else {
                    context.pop();
                  }
                },
              )
            : _buildForm(isSetup),
        ),
      ),
    );
  }

  Widget _buildForm(bool isSetup) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSetup)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Nhập thông tin sức khỏe để Snaf tính mục tiêu dinh dưỡng phù hợp cho bạn.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF6B7280),
                    height: 1.5,
                  ),
                ),
              ),
            const _FieldLabel('Họ và tên'),
            const SizedBox(height: 8),
            NeuTextField(
              hint: 'Nguyễn Văn A',
              controller: _fullNameCtrl,
              main: true,
              textInputAction: TextInputAction.next,
              validator: (v) {
                final trimmed = (v ?? '').trim();
                if (trimmed.isEmpty) return null;
                if (trimmed.length > 100) return 'Tối đa 100 ký tự';
                return null;
              },
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
            ),
            const SizedBox(height: 18),

            const _FieldLabel('Ngày sinh'),
            const SizedBox(height: 8),
            NeuTapField(
              text: _dob != null
                  ? DateFormat('dd/MM/yyyy').format(_dob!)
                  : 'Chọn ngày sinh',
              isPlaceholder: _dob == null,
              onTap: _pickDob,
              main: true,
              errorText: _dobError,
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
            ),
            const SizedBox(height: 18),

            const _FieldLabel('Giới tính'),
            const SizedBox(height: 8),
            _ChoiceChips<Gender>(
              values: Gender.values,
              label: (g) => g.label,
              selected: _gender,
              errorText: _genderError,
              onChanged: (g) => setState(() {
                _gender = g;
                _genderError = null;
              }),
            ),
            const SizedBox(height: 18),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel('Chiều cao (cm)'),
                      const SizedBox(height: 8),
                      NeuTextField(
                        hint: '170',
                        controller: _heightCtrl,
                        main: true,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        textInputAction: TextInputAction.next,
                        validator: _heightValidator,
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
                      const _FieldLabel('Cân nặng (kg)'),
                      const SizedBox(height: 8),
                      NeuTextField(
                        hint: '65.5',
                        controller: _weightCtrl,
                        main: true,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        textInputAction: TextInputAction.next,
                        validator: _weightValidator,
                        style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
                        hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            const _FieldLabel('Mức vận động'),
            const SizedBox(height: 8),
            _ChoiceChips<ActivityLevel>(
              values: ActivityLevel.values,
              label: (a) => a.label,
              selected: _activity,
              errorText: _activityError,
              onChanged: (a) => setState(() {
                _activity = a;
                _activityError = null;
              }),
            ),
            const SizedBox(height: 18),

            const _FieldLabel('Mục tiêu'),
            const SizedBox(height: 8),
            _ChoiceChips<Goal>(
              values: Goal.values,
              label: (g) => g.label,
              selected: _goal,
              errorText: _goalError,
              onChanged: (g) => setState(() {
                _goal = g;
                _goalError = null;
              }),
            ),
            const SizedBox(height: 18),

            const _FieldLabel('Cân nặng mục tiêu (kg) — không bắt buộc'),
            const SizedBox(height: 8),
            NeuTextField(
              hint: '60',
              controller: _targetWeightCtrl,
              main: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              validator: _targetWeightValidator,
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937)),
              hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8)),
            ),
            const SizedBox(height: 28),

            NeuButton(
              onPressed: _submit,
              loading: _saving,
              tone: NeuTones.violetPink,
              height: 54,
              child: Text('Lưu hồ sơ', style: NeuText.button16Ink),
            ),
          ],
        ),
      ),
    );
  }

  String? _heightValidator(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return 'Bắt buộc';
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null) return 'Không hợp lệ';
    if (value < 100 || value > 250) return 'Từ 100 đến 250 cm';
    return null;
  }

  String? _weightValidator(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return 'Bắt buộc';
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null) return 'Không hợp lệ';
    if (value < 30 || value > 300) return 'Từ 30 đến 300 kg';
    return null;
  }

  String? _targetWeightValidator(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null) return 'Không hợp lệ';
    if (value < 30 || value > 300) return 'Từ 30 đến 300 kg';
    return null;
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF4B5563),
      ),
    );
  }
}

class _ChoiceChips<T> extends StatelessWidget {
  final List<T> values;
  final String Function(T) label;
  final T? selected;
  final ValueChanged<T> onChanged;
  final String? errorText;

  const _ChoiceChips({
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: values.map((v) {
            final isSel = v == selected;
            return NeuChip(
              selected: isSel,
              onTap: () => onChanged(v),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                label(v),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSel ? NeuTones.violet.onColor : const Color(0xFF374151),
                ),
              ),
            );
          }).toList(),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Text(
              errorText!,
              style: const TextStyle(fontSize: 11, color: NeuColors.errorRing),
            ),
          ),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  final NutritionTargets targets;
  final ProfileFormMode mode;
  final VoidCallback onContinue;

  const _ResultView({
    required this.targets,
    required this.mode,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Đã lưu hồ sơ!',
            style: GoogleFonts.baloo2(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Đây là mục tiêu dinh dưỡng hàng ngày dành cho bạn.',
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),
          NeuCard(
            tone: NeuTones.lavenderCard,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  targets.calories.toStringAsFixed(0),
                  style: GoogleFonts.baloo2(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF5826A8),
                  ),
                ),
                Text(
                  'kcal / ngày',
                  style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF6B7280)),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _MacroStat(label: 'Protein', value: targets.proteinG),
                    _MacroStat(label: 'Chất béo', value: targets.fatG),
                    _MacroStat(label: 'Tinh bột', value: targets.carbsG),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          NeuButton(
            onPressed: onContinue,
            tone: NeuTones.violetPink,
            height: 54,
            child: Text(
              mode == ProfileFormMode.setup ? 'Vào trang chủ' : 'Xong',
              style: NeuText.button16Ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  final String label;
  final double value;

  const _MacroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '${value.toStringAsFixed(0)}g',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF6B7280))),
      ],
    );
  }
}
