import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/health_profile.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/profile_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';
import 'widgets/profile_option_card.dart';
import 'widgets/profile_result_view.dart';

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

  int _step = 0;
  bool _forward = true;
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
        heightCm: double.parse(_heightCtrl.text.trim().replaceAll(',', '.')),
        weightKg: double.parse(_weightCtrl.text.trim().replaceAll(',', '.')),
        activityLevel: _activity!,
        goal: _goal!,
        targetWeightKg:
            targetWeightText.isEmpty ? null : double.parse(targetWeightText.replaceAll(',', '.')),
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
      AppToast.error(context, AppMessages.genericError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _isSetup => widget.mode == ProfileFormMode.setup;

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _forward = step > _step;
      _step = step;
    });
  }

  /// Chỉ kiểm tra field của bước hiện tại rồi mới sang bước kế.
  void _next() {
    if (_saving) return;
    final formValid = _formKey.currentState?.validate() ?? false;
    switch (_step) {
      case 0:
        setState(() {
          _dobError =
              _dob == null ? 'Vui lòng chọn ngày sinh' : _validateDobAge(_dob!);
          _genderError = _gender == null ? 'Vui lòng chọn giới tính' : null;
        });
        if (formValid && _dobError == null && _genderError == null) _goTo(1);
      case 1:
        if (formValid) _goTo(2);
      case 2:
        setState(() {
          _activityError =
              _activity == null ? 'Vui lòng chọn mức vận động' : null;
        });
        if (_activityError == null) _goTo(3);
      default:
        _submit();
    }
  }

  static final _inputStyle =
      GoogleFonts.inter(fontSize: 14, color: AppColors.ink);
  static final _inputHint =
      GoogleFonts.inter(fontSize: 14, color: AppColors.inputHint);

  static const _stepTitles = [
    'Giới thiệu về bạn',
    'Chỉ số cơ thể',
    'Mức vận động',
    'Mục tiêu',
  ];
  static const _stepSubtitles = [
    'Snaf dùng thông tin này để tính mục tiêu dinh dưỡng phù hợp với bạn.',
    'Chiều cao và cân nặng hiện tại của bạn.',
    'Mức vận động trung bình mỗi tuần của bạn là gì?',
    'Bạn muốn đạt được điều gì?',
  ];

  @override
  Widget build(BuildContext context) {
    final isSetup = _isSetup;
    final showResult = _savedTargets != null;
    return PopScope(
      canPop: !isSetup || _step == 0 || showResult,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isSetup && _step > 0) _goTo(_step - 1);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: !isSetup,
          title: Text(
            isSetup ? 'Hoàn thiện hồ sơ' : 'Chỉnh sửa hồ sơ',
            style: GoogleFonts.baloo2(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
        body: SafeArea(
          child: showResult
              ? ProfileResultView(
                  targets: _savedTargets!,
                  isSetup: isSetup,
                  onContinue: () {
                    if (isSetup) {
                      context.go(AppRoutes.mainHome);
                    } else {
                      context.pop();
                    }
                  },
                )
              : (isSetup ? _buildWizard() : _buildEditForm()),
        ),
      ),
    );
  }

  // ── Setup: wizard 4 bước ────────────────────────────────────────────────

  Widget _buildWizard() {
    final reduce = MediaQuery.of(context).disableAnimations;
    final isLast = _step == _stepTitles.length - 1;
    return Form(
      key: _formKey,
      child: Column(
        children: [
          _WizardHeader(
            step: _step,
            total: _stepTitles.length,
            title: _stepTitles[_step],
            subtitle: _stepSubtitles[_step],
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: AnimatedSwitcher(
                duration:
                    reduce ? Duration.zero : const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(_forward ? 0.08 : -0.08, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, if (current != null) current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: _stepBody(_step),
                ),
              ),
            ),
          ),
          _BottomBar(
            child: Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    flex: 2,
                    child: NeuButton(
                      onPressed: _saving ? null : () => _goTo(_step - 1),
                      tone: NeuTones.secondaryButton,
                      height: 54,
                      semanticLabel: 'Quay lại bước trước',
                      child: Text('Quay lại', style: NeuText.button16Ink),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 3,
                  child: NeuButton(
                    onPressed: _next,
                    loading: _saving,
                    tone: NeuTones.violetPink,
                    height: 54,
                    child: Text(
                      isLast ? 'Hoàn tất' : 'Tiếp tục',
                      style: NeuText.button16Ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepBody(int step) => switch (step) {
        0 => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameField(),
              const SizedBox(height: 18),
              _dobField(),
              const SizedBox(height: 18),
              _genderField(),
            ],
          ),
        1 => _bodyFields(),
        2 => _activityField(),
        _ => _goalFields(),
      };

  // ── Edit: một trang cuộn, chia nhóm ─────────────────────────────────────

  Widget _buildEditForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                _Section(
                  title: 'Thông tin cá nhân',
                  icon: Icons.person_rounded,
                  children: [
                    _nameField(),
                    _dobField(),
                    _genderField(),
                  ],
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Chỉ số cơ thể',
                  icon: Icons.monitor_weight_rounded,
                  children: [_bodyFields()],
                ),
                const SizedBox(height: 16),
                _Section(
                  title: 'Vận động & mục tiêu',
                  icon: Icons.flag_rounded,
                  children: [
                    _activityField(),
                    _goalFields(),
                  ],
                ),
              ],
            ),
          ),
          _BottomBar(
            child: NeuButton(
              onPressed: _submit,
              loading: _saving,
              tone: NeuTones.violetPink,
              height: 54,
              child: Text('Lưu hồ sơ', style: NeuText.button16Ink),
            ),
          ),
        ],
      ),
    );
  }

  // ── Các nhóm field dùng chung cho wizard + edit ─────────────────────────

  Widget _nameField() => ProfileField(
        label: 'Họ và tên (không bắt buộc)',
        child: NeuTextField(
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

  Widget _dobField() => ProfileField(
        label: 'Ngày sinh',
        child: NeuTapField(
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

  Widget _genderField() => ProfileField(
        label: 'Giới tính',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < Gender.values.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: ProfileOptionCard(
                      vertical: true,
                      icon: Gender.values[i].icon,
                      title: Gender.values[i].label,
                      selected: _gender == Gender.values[i],
                      onTap: () => setState(() {
                        _gender = Gender.values[i];
                        _genderError = null;
                      }),
                    ),
                  ),
                ],
              ],
            ),
            NeuFieldError(message: _genderError, tailX: 16),
          ],
        ),
      );

  Widget _unit(String text) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textSubtle,
          ),
        ),
      );

  Widget _numField({
    required String label,
    required String hint,
    required String unit,
    required TextEditingController controller,
    required String? Function(String?) validator,
    TextInputAction action = TextInputAction.next,
  }) =>
      ProfileField(
        label: label,
        child: NeuTextField(
          hint: hint,
          controller: controller,
          main: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: action,
          validator: validator,
          onChanged: (_) => setState(() {}),
          suffixIcon: _unit(unit),
          style: _inputStyle,
          hintStyle: _inputHint,
        ),
      );

  Widget _bodyFields() {
    final bmi = _bmi();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _numField(
                label: 'Chiều cao',
                hint: '170',
                unit: 'cm',
                controller: _heightCtrl,
                validator: _heightValidator,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _numField(
                label: 'Cân nặng',
                hint: '65.5',
                unit: 'kg',
                controller: _weightCtrl,
                validator: _weightValidator,
              ),
            ),
          ],
        ),
        if (bmi != null) ...[
          const SizedBox(height: 14),
          _BmiHint(bmi: bmi),
        ],
      ],
    );
  }

  /// BMI chỉ để tham khảo; null khi chiều cao/cân nặng chưa hợp lệ.
  double? _bmi() {
    if (_heightValidator(_heightCtrl.text) != null ||
        _weightValidator(_weightCtrl.text) != null) {
      return null;
    }
    final h = double.parse(_heightCtrl.text.trim().replaceAll(',', '.')) / 100;
    final w = double.parse(_weightCtrl.text.trim().replaceAll(',', '.'));
    return w / (h * h);
  }

  Widget _activityField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_isSetup) ...[
            const ProfileFieldLabel('Mức vận động'),
            const SizedBox(height: 8),
          ],
          for (final a in ActivityLevel.values) ...[
            ProfileOptionCard(
              icon: a.icon,
              title: a.label,
              description: a.description,
              selected: _activity == a,
              onTap: () => setState(() {
                _activity = a;
                _activityError = null;
              }),
            ),
            const SizedBox(height: 10),
          ],
          NeuFieldError(message: _activityError, tailX: 16),
        ],
      );

  Widget _goalFields() {
    final goalSelected = _goal != null;
    final emphasize = _goal == Goal.lose || _goal == Goal.gain;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_isSetup) ...[
          const ProfileFieldLabel('Mục tiêu'),
          const SizedBox(height: 8),
        ],
        for (final g in Goal.values) ...[
          ProfileOptionCard(
            icon: g.icon,
            title: g.label,
            description: g.description,
            selected: _goal == g,
            onTap: () => setState(() {
              _goal = g;
              _goalError = null;
            }),
          ),
          const SizedBox(height: 10),
        ],
        NeuFieldError(message: _goalError, tailX: 16),
        if (goalSelected) ...[
          const SizedBox(height: 8),
          _numField(
            label: emphasize
                ? 'Cân nặng mục tiêu (không bắt buộc)'
                : 'Cân nặng mong muốn (không bắt buộc)',
            hint: '60',
            unit: 'kg',
            controller: _targetWeightCtrl,
            validator: _targetWeightValidator,
            action: TextInputAction.done,
          ),
        ],
      ],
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

class _WizardHeader extends StatelessWidget {
  final int step;
  final int total;
  final String title;
  final String subtitle;

  const _WizardHeader({
    required this.step,
    required this.total,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'Bước ${step + 1} trên $total',
                  excludeSemantics: true,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: (step + 1) / total),
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 8,
                        backgroundColor: AppColors.lavenderLine,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.violetInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Bước ${step + 1}/$total',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSubtle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Semantics(
            header: true,
            child: Text(
              title,
              style: GoogleFonts.baloo2(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 14,
              height: 1.45,
              color: AppColors.textSubtle,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vùng nút cố định dưới cùng (nằm trong SafeArea của body).
class _BottomBar extends StatelessWidget {
  final Widget child;
  const _BottomBar({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.lavenderLine)),
      ),
      child: child,
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: AppColors.violetInk),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: GoogleFonts.baloo2(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          for (final c in children) ...[
            const SizedBox(height: 16),
            c,
          ],
        ],
      ),
    );
  }
}

class _BmiHint extends StatelessWidget {
  final double bmi;
  const _BmiHint({required this.bmi});

  String get _category {
    if (bmi < 18.5) return 'Thiếu cân';
    if (bmi < 25) return 'Bình thường';
    if (bmi < 30) return 'Thừa cân';
    return 'Béo phì';
  }

  @override
  Widget build(BuildContext context) {
    final text = 'BMI ${bmi.toStringAsFixed(1)} · $_category';
    return Semantics(
      liveRegion: true,
      label: '$text. Chỉ mang tính tham khảo.',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.lavenderFill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.favorite_rounded,
                size: 20, color: AppColors.violetInk),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.violetInk,
                    ),
                  ),
                  Text(
                    'Chỉ mang tính tham khảo',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSubtle,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
