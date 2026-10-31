import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/meal_entry.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/analysis_job_provider.dart';
import '../../providers/nutrition_result_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../utils/picked_image.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/meal_score_card.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/nutrition_result/analyzing_card.dart';
import '../../widgets/nutrition_result/editable_meal_item.dart';
import '../../widgets/nutrition_result/local_meal_item_sheet.dart';
import '../../widgets/nutrition_result/note_input_card.dart';
import '../../widgets/nutrition_result/nutrition_totals_card.dart';
import '../../widgets/nutrition_result/outcome_card.dart';
import '../../widgets/nutrition_result/photo_review.dart';
import '../../widgets/nutrition_result/result_style.dart';

const _kMealTypeName = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

// ─── Màn hình kết quả phân tích dinh dưỡng ────────────────────────────────────

class NutritionResultScreen extends ConsumerStatefulWidget {
  /// Đường dẫn file ảnh vừa chụp/chọn, truyền từ màn camera. null = mở lại từ
  /// pill nổi (hoặc sau khi rời màn lúc đang phân tích) → lấy ảnh + trạng thái
  /// từ job phân tích nền ([analysisJobProvider]).
  final String? imagePath;

  const NutritionResultScreen({super.key, this.imagePath});

  @override
  ConsumerState<NutritionResultScreen> createState() =>
      _NutritionResultScreenState();
}

class _NutritionResultScreenState extends ConsumerState<NutritionResultScreen> {
  final _noteCtrl = TextEditingController();
  final _noteFocus = FocusNode();
  late final AnalysisJobNotifier _jobNotifier;
  late final NutritionResultNotifier _flow;

  /// Ảnh cuối cùng đã hiển thị — giữ cho màn khi job bị xoá lúc lưu xong.
  String? _lastPath;
  bool _leaving = false;

  NutritionResultState get _s =>
      ref.read(nutritionResultProvider(widget.imagePath));

  @override
  void initState() {
    super.initState();
    _jobNotifier = ref.read(analysisJobProvider.notifier);
    _flow = ref.read(nutritionResultProvider(widget.imagePath).notifier);
    // Đang xem màn này → pill nền không cần toast "đã xong".
    _jobNotifier.resultScreenOpen = true;
    // Mở lại khi job đã xong → đánh dấu đã xem / mở paywall nếu hết lượt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _flow.onJobSettled();
    });
  }

  @override
  void dispose() {
    _jobNotifier.resultScreenOpen = false;
    // Không sửa provider ngay trong lúc unmount cây widget → đẩy sang microtask.
    if (!_flow.saved) {
      final notifier = _jobNotifier;
      Future.microtask(notifier.markUnseen);
    }
    _noteCtrl.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  void _onFlowChanged(NutritionResultState? prev, NutritionResultState next) {
    if (next.event == null || next.eventSeq == prev?.eventSeq) return;
    switch (next.event!) {
      case NutritionResultEvent.paywall:
        showPaywall(context, PaywallReason.photoLimit);
      case NutritionResultEvent.saved:
        AppToast.success(context, 'Đã lưu bữa ăn');
        context.go(AppRoutes.mainHome);
      case NutritionResultEvent.saveFailed:
        AppToast.error(context, next.eventMessage!);
    }
  }

  // ── Job phân tích nền ────────────────────────────────────────────────────

  /// Bắt đầu phân tích nền (hoặc chạy lại job lỗi với cùng ảnh + ghi chú).
  void _analyze() {
    FocusScope.of(context).unfocus();
    _flow.analyze(_noteCtrl.text);
  }

  /// Chụp lại: bỏ job (nếu đang chi phối màn) rồi về camera.
  void _retake() {
    _flow.discardJob();
    if (widget.imagePath != null && context.canPop()) {
      context.pop();
    } else {
      // Mở từ pill (không có camera bên dưới) → thay màn này bằng camera.
      context.pushReplacement(
        '${AppRoutes.mainCamera}?from=${AppRoutes.mainHome}',
      );
    }
  }

  /// Rời màn khi đang phân tích — job vẫn chạy, pill báo khi xong.
  void _leaveWhileAnalyzing() => context.go(AppRoutes.mainHome);

  /// Kết quả "không thấy món": trả ảnh về bước nhập để user thêm ghi chú.
  void _restoreToInput() {
    final note = _flow.restoreToInput();
    if (note == null) return;
    if (_noteCtrl.text.isEmpty) _noteCtrl.text = note;
    // Ô ghi chú dựng ở lượt sau → focus (cuộn tới + mở bàn phím).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _noteFocus.requestFocus();
    });
  }

  void _onBack(ResultStatus status) {
    switch (status) {
      case ResultStatus.analyzing:
        _leaveWhileAnalyzing();
      case ResultStatus.success:
        context.canPop() ? context.pop() : context.go(AppRoutes.mainHome);
      case ResultStatus.input:
      case ResultStatus.error:
      case ResultStatus.noFood:
        _retake();
    }
  }

  // ── Chỉnh sửa danh sách món ──────────────────────────────────────────────

  Future<void> _openItemSheet({EditableMealItem? existing}) async {
    final result = await showModalBottomSheet<MealItemInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LocalMealItemSheet(existing: existing),
    );
    if (result == null || !mounted) return;
    _flow.upsertItem(result, existingId: existing?.id);
  }

  // ── Chọn ngày ────────────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _s.date,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: 'Chọn ngày ăn',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) _flow.setDate(picked);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nutritionResultProvider(widget.imagePath));
    ref.listen(nutritionResultProvider(widget.imagePath), _onFlowChanged);

    final job = s.activeJob;
    final path = job?.imagePath ?? (s.capturePath ?? _lastPath);

    // Không có ảnh (mở lại khi job đã bị xoá...) → quay lại.
    if (path == null) {
      if (!_leaving) {
        _leaving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context.canPop() ? context.pop() : context.go(AppRoutes.mainHome);
        });
      }
      return const Scaffold(backgroundColor: Colors.white);
    }
    _lastPath = path;

    final status = s.status;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack(status);
      },
      child: status == ResultStatus.success
          ? _buildSuccessScaffold(path, s)
          : _buildReviewScaffold(path, status, job),
    );
  }

  /// Kết quả thành công: ảnh nhỏ + danh sách món chỉnh sửa/lưu.
  Widget _buildSuccessScaffold(String path, NutritionResultState s) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeaderPhoto(path),
              const SizedBox(height: 20),
              _buildSuccess(s),
            ],
          ),
        ),
      ),
    );
  }

  /// Màn xác nhận ảnh + kết quả không thành (chưa có món để sửa): ảnh lớn,
  /// nội dung theo trạng thái, thanh hành động cố định ở đáy khi nhập ghi chú.
  Widget _buildReviewScaffold(
      String path, ResultStatus status, AnalysisJob? job) {
    final isInput = status == ResultStatus.input;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final (title, subtitle) = switch (status) {
      ResultStatus.input || ResultStatus.analyzing => (
          'Xác nhận ảnh',
          'Kiểm tra ảnh rõ món ăn rồi bấm Phân tích',
        ),
      ResultStatus.noFood => ('Kết quả phân tích', 'AI chưa tìm thấy món ăn'),
      _ => ('Kết quả phân tích', 'Có lỗi khi phân tích ảnh'),
    };

    final badge = switch (status) {
      ResultStatus.noFood => const PhotoHeroBadge(
          text: 'Không thấy món ăn',
          icon: Icons.no_food_rounded,
          color: AppColors.amber800,
          bg: AppColors.warningLight,
        ),
      ResultStatus.error => const PhotoHeroBadge(
          text: 'Chưa phân tích được',
          icon: Icons.error_outline_rounded,
          color: AppColors.red800,
          bg: AppColors.errorLight,
        ),
      _ => null,
    };

    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: isInput
          ? PhotoReviewActionBar(onAnalyze: _analyze, onRetake: _retake)
          : null,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.resultGradientTop, Colors.white],
            stops: [0, 0.46],
          ),
        ),
        child: SafeArea(
          bottom: !isInput,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PhotoReviewHeader(
                      title: title,
                      subtitle: subtitle,
                      onBack: () => _onBack(status),
                    ),
                    const SizedBox(height: 16),
                    PhotoHero(
                      path: path,
                      analyzing: status == ResultStatus.analyzing,
                      badge: badge,
                    ),
                    const SizedBox(height: 18),
                    // Đổi trạng thái → nội dung hiện dần (tắt khi giảm chuyển động).
                    TweenAnimationBuilder<double>(
                      key: ValueKey(status),
                      tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      builder: (_, t, child) =>
                          Opacity(opacity: t, child: child),
                      child: _buildReviewBody(status, job),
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

  Widget _buildReviewBody(ResultStatus status, AnalysisJob? job) {
    switch (status) {
      case ResultStatus.input:
        return NoteInputCard(
          controller: _noteCtrl,
          focusNode: _noteFocus,
          onSubmitted: _analyze,
        );
      case ResultStatus.analyzing:
        return AnalyzingCard(
          startedAt: job?.startedAt ?? DateTime.now(),
          onLeave: _leaveWhileAnalyzing,
        );
      case ResultStatus.error:
        return _buildError(job?.error);
      case ResultStatus.noFood:
        return _buildNoFood(job);
      case ResultStatus.success:
        return const SizedBox.shrink(); // success dùng scaffold riêng
    }
  }

  Widget _buildHeaderPhoto(String path) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: NeuDepth.s),
        child: Container(
          width: 160,
          height: 160,
          padding: const EdgeInsets.all(3),
          decoration: neuDeco(
            NeuTones.lavenderCard,
            r: 20,
            d: NeuDepth.s,
            g: ResultStyle.cardGradient,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: pickedImage(path, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  // ── Kết quả không thành ──────────────────────────────────────────────────

  Widget _buildError(ApiException? error) {
    final limit = error?.code == 'ai_daily_limit_exceeded';
    final offline =
        error?.code == 'network_error' || error?.code == 'network_timeout';
    return OutcomeCard(
      tone: OutcomeTone.error,
      icon: limit
          ? Icons.hourglass_bottom_rounded
          : offline
              ? Icons.cloud_off_rounded
              : Icons.error_outline_rounded,
      title: limit
          ? 'Hết lượt phân tích hôm nay'
          : offline
              ? 'Mất kết nối'
              : 'Phân tích chưa thành công',
      message: error != null
          ? friendlyAnalysisError(error)
          : AppMessages.genericError,
      primary: limit
          ? OutcomeAction(
              label: 'Nâng cấp Pro',
              icon: Icons.workspace_premium_rounded,
              onPressed: () => showPaywall(context, PaywallReason.photoLimit),
            )
          : OutcomeAction(
              label: 'Thử lại',
              icon: Icons.refresh_rounded,
              onPressed: _analyze,
            ),
      secondary: OutcomeAction(
        label: 'Chụp lại',
        icon: Icons.photo_camera_rounded,
        onPressed: _retake,
      ),
    );
  }

  Widget _buildNoFood(AnalysisJob? job) {
    final saw = job?.result?.description;
    return OutcomeCard(
      tone: OutcomeTone.warn,
      icon: Icons.no_food_rounded,
      title: 'Không thấy món ăn trong ảnh',
      message:
          'AI chưa nhận ra đồ ăn hay thức uống nào. Hãy chụp lại, hoặc thêm ghi chú mô tả món rồi thử lại.',
      aiSaw: (saw != null && saw.isNotEmpty) ? saw : null,
      showTips: true,
      primary: OutcomeAction(
        label: 'Chụp lại',
        icon: Icons.photo_camera_rounded,
        onPressed: _retake,
      ),
      secondary: OutcomeAction(
        label: 'Thêm ghi chú & thử lại',
        icon: Icons.edit_note_rounded,
        onPressed: _restoreToInput,
      ),
    );
  }

  Widget _buildSuccess(NutritionResultState s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (s.description != null && s.description!.isNotEmpty) ...[
          Text(
            s.description!,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ResultStyle.ink,
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Bữa + ngày
        _buildMealTypeSelector(s),
        _buildScoringHint(s),
        const SizedBox(height: 12),
        _buildDateRow(s),
        const SizedBox(height: 20),

        // Card tổng calo & dinh dưỡng
        NutritionTotalsCard(
          calories: s.totalCalories,
          fatG: s.totalFat,
          carbsG: s.totalCarbs,
          proteinG: s.totalProtein,
        ),
        const SizedBox(height: 20),

        // Chip đặc điểm bữa ăn (flags AI)
        if (s.flags.isNotEmpty) ...[
          MealFlagsRow(flags: s.flags),
          const SizedBox(height: 16),
        ],

        // Card chấm điểm bữa ăn (AI feature #1) — ẩn nếu chưa có điểm (hồ sơ
        // chưa đủ targets hoặc backend cũ chưa hỗ trợ).
        if (s.score != null) ...[
          MealScoreCard(score: s.score, comment: s.comment, loading: s.scoring),
          const SizedBox(height: 20),
        ],

        // Danh sách món
        _buildItemsHeader(s),
        const SizedBox(height: 10),
        ...s.items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildItemRow(item),
          ),
        ),
        const SizedBox(height: 6),
        _buildAddItemButton(),
        const SizedBox(height: 28),

        _buildSaveButton(s),
      ],
    );
  }

  Widget _buildMealTypeSelector(NutritionResultState s) {
    return Row(
      children: MealType.values.map((type) {
        final selected = type == s.mealType;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: NeuChip(
            selected: selected,
            onTap: () {
              _flow.setMealType(type);
            },
            child: Text(
              _kMealTypeName[type]!,
              style: selected ? NeuText.chip12Ink : NeuText.chip12Ink,
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Dòng nhỏ muted dưới selector loại bữa: "Đang chấm theo {bữa} · mức gợi ý
  /// ~{budget} kcal" — chỉ hiện khi đã có điểm và backend trả mealBudgetCalories
  /// (backend cũ không có field này thì ẩn luôn). Đổi loại bữa → rescore →
  /// score cập nhật → dòng này tự cập nhật theo.
  Widget _buildScoringHint(NutritionResultState s) {
    final budget = s.score?.mealBudgetCalories;
    if (budget == null) return const SizedBox.shrink();
    final mealName = _kMealTypeName[s.mealType]!;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Đang chấm theo $mealName · mức gợi ý ~$budget kcal',
        style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted),
      ),
    );
  }

  Widget _buildDateRow(NutritionResultState s) {
    final dateStr = DateFormat('dd/MM/yyyy').format(s.date);
    return GestureDetector(
      onTap: _pickDate,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_rounded,
              size: 16, color: ResultStyle.muted),
          const SizedBox(width: 8),
          Text(
            dateStr,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: ResultStyle.ink,
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.keyboard_arrow_down_rounded,
              size: 18, color: ResultStyle.muted),
        ],
      ),
    );
  }

  Widget _buildItemsHeader(NutritionResultState s) {
    return Text(
      'Món ăn (${s.items.length})',
      style: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: ResultStyle.ink,
      ),
    );
  }

  Widget _buildItemRow(EditableMealItem item) {
    final qtyStr = item.quantity != null
        ? '${_fmtNum(item.quantity!)}${item.unit != null ? ' ${item.unit}' : ''}'
        : (item.unit ?? '');

    return NeuCard.listItem(
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _openItemSheet(existing: item),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ResultStyle.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (qtyStr.isNotEmpty) qtyStr,
                      '${item.calories.toStringAsFixed(0)} kcal',
                    ].join(' · '),
                    style: GoogleFonts.inter(
                        fontSize: 12, color: ResultStyle.muted),
                  ),
                ],
              ),
            ),
          ),
          NeuIconButton(
            icon: Icons.delete_outline_rounded,
            size: 38,
            iconSize: 18,
            iconColor: AppColors.errorInk,
            tone: NeuTones.errorSoft,
            onPressed: () => _flow.removeItem(item.id),
          ),
        ],
      ),
    );
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Widget _buildAddItemButton() {
    return NeuButton(
      onPressed: () => _openItemSheet(),
      tone: NeuTones.secondaryButton,
      height: 48,
      depth: NeuDepth.m,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_rounded, color: ResultStyle.ink, size: 20),
          const SizedBox(width: 6),
          Text(
            'Thêm món',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ResultStyle.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(NutritionResultState s) {
    final enabled = s.items.isNotEmpty && !s.saving;
    return Center(
      child: NeuButton(
        onPressed: enabled ? _flow.save : null,
        loading: s.saving,
        tone: NeuTones.violetPink,
        width: 220,
        height: 54,
        child: Text('Lưu bữa ăn', style: NeuText.button16Ink),
      ),
    );
  }
}
