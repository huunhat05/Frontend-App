import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/health_profile.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/profile_provider.dart';
import '../../utils/responsive.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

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
      AppToast.error(context, e.friendlyMessage);
    } catch (_) {
      if (!mounted) return;
      AppToast.error(context, 'Có lỗi xảy ra, vui lòng thử lại.');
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
        // Màn rộng: kết quả căn giữa tối đa 560px; form trải 2 cột tối đa
        // 920px (mobile không đổi).
        child: _savedTargets == null
            ? LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= kWideContentWidth;
                  return MaxWidthBox(
                    maxWidth: wide ? 920 : 560,
                    // PC: form bám lề trái, thẳng hàng với tiêu đề trang.
                    alignment: wide ? Alignment.topLeft : Alignment.topCenter,
                    child: _buildForm(isSetup, wide: wide),
                  );
                },
              )
            : MaxWidthBox(
                maxWidth: 560,
                child: _ResultView(
                  targets: _savedTargets!,
                  mode: widget.mode,
                  onContinue: () {
                    if (isSetup) {
                      context.go(AppRoutes.mainHome);
                    } else {
                      context.pop();
                    }
                  },
                ),
              ),
      ),
    );
  }

  static final _inputStyle =
      GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1F2937));
  static final _inputHint =
      GoogleFonts.inter(fontSize: 14, color: const Color(0xFFB8BEC8));

  Widget _field(String label, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [_FieldLabel(label), const SizedBox(height: 8), child],
      );

  /// [wide] (PC): các ô xếp 2 cột, nhóm lựa chọn trải ngang thành một hàng.
  Widget _buildForm(bool isSetup, {bool wide = false}) {
    final intro = Text(
      'Nhập thông tin sức khỏe để Snaf tính mục tiêu dinh dưỡng phù hợp cho bạn.',
      style: GoogleFonts.inter(
        fontSize: 13,
        color: const Color(0xFF6B7280),
        height: 1.5,
      ),
    );

    final name = _field(
      'Họ và tên',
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
        style: _inputStyle,
        hintStyle: _inputHint,
      ),
    );

    final dob = _field(
      'Ngày sinh',
      NeuTapField(
        text: _dob != null
            ? DateFormat('dd/MM/yyyy').format(_dob!)
            : 'Chọn ngày sinh',
        isPlaceholder: _dob == null,
        onTap: _pickDob,
        main: true,
        errorText: _dobError,
        style: _inputStyle,
        hintStyle: _inputHint,
      ),
    );

    final gender = _field(
      'Giới tính',
      _ChoiceChips<Gender>(
        values: Gender.values,
        label: (g) => g.label,
        selected: _gender,
        errorText: _genderError,
        expand: wide,
        onChanged: (g) => setState(() {
          _gender = g;
          _genderError = null;
        }),
      ),
    );

    final height = _field(
      'Chiều cao (cm)',
      NeuTextField(
        hint: '170',
        controller: _heightCtrl,
        main: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        validator: _heightValidator,
        style: _inputStyle,
        hintStyle: _inputHint,
      ),
    );

    final weight = _field(
      'Cân nặng (kg)',
      NeuTextField(
        hint: '65.5',
        controller: _weightCtrl,
        main: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        validator: _weightValidator,
        style: _inputStyle,
        hintStyle: _inputHint,
      ),
    );

    final heightWeight = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: height),
        const SizedBox(width: 12),
        Expanded(child: weight),
      ],
    );

    final activity = _field(
      'Mức vận động',
      _ChoiceChips<ActivityLevel>(
        values: ActivityLevel.values,
        label: (a) => a.label,
        selected: _activity,
        errorText: _activityError,
        expand: wide,
        onChanged: (a) => setState(() {
          _activity = a;
          _activityError = null;
        }),
      ),
    );

    final goal = _field(
      'Mục tiêu',
      _ChoiceChips<Goal>(
        values: Goal.values,
        label: (g) => g.label,
        selected: _goal,
        errorText: _goalError,
        expand: wide,
        onChanged: (g) => setState(() {
          _goal = g;
          _goalError = null;
        }),
      ),
    );

    final targetWeight = _field(
      'Cân nặng mục tiêu (kg) — không bắt buộc',
      NeuTextField(
        hint: '60',
        controller: _targetWeightCtrl,
        main: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        validator: _targetWeightValidator,
        style: _inputStyle,
        hintStyle: _inputHint,
      ),
    );

    final submit = NeuButton(
      onPressed: _submit,
      loading: _saving,
      tone: NeuTones.violetPink,
      height: 54,
      width: wide ? 240 : double.infinity,
      child: Text('Lưu hồ sơ', style: NeuText.button16Ink),
    );

    if (wide) {
      Widget pair(Widget left, Widget right) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: 28),
              Expanded(child: right),
            ],
          );
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 40),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isSetup) ...[intro, const SizedBox(height: 20)],
              pair(name, dob),
              const SizedBox(height: 22),
              pair(gender, heightWeight),
              const SizedBox(height: 22),
              activity,
              const SizedBox(height: 22),
              pair(goal, targetWeight),
              const SizedBox(height: 32),
              Align(alignment: Alignment.centerRight, child: submit),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSetup)
              Padding(padding: const EdgeInsets.only(bottom: 16), child: intro),
            name,
            const SizedBox(height: 18),
            dob,
            const SizedBox(height: 18),
            gender,
            const SizedBox(height: 18),
            heightWeight,
            const SizedBox(height: 18),
            activity,
            const SizedBox(height: 18),
            goal,
            const SizedBox(height: 18),
            targetWeight,
            const SizedBox(height: 28),
            submit,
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

  /// PC: các lựa chọn chia đều trên MỘT hàng (như segmented) thay vì xếp chồng.
  final bool expand;

  const _ChoiceChips({
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.errorText,
    this.expand = false,
  });

  Widget _chip(T v) {
    final isSel = v == selected;
    return NeuChip(
      selected: isSel,
      onTap: () => onChanged(v),
      height: expand ? 46 : null,
      padding: expand
          ? const EdgeInsets.symmetric(horizontal: 8)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(
        label(v),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isSel ? NeuTones.violet.onColor : const Color(0xFF374151),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (expand)
          Row(
            children: [
              for (var i = 0; i < values.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _chip(values[i])),
              ],
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: values.map(_chip).toList(),
          ),
        NeuFieldError(message: errorText, tailX: 16),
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
