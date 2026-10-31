import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/food_analysis.dart';
import '../../data/models/meal_entry.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/analysis_job_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/nutrition_provider.dart';
import '../../utils/meal_save_operation.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../utils/debounced_request_runner.dart';
import '../../utils/picked_image.dart';
import '../../utils/review_prompt.dart';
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

/// Suy ra loại bữa mặc định theo giờ local hiện tại.
MealType _defaultMealType(DateTime now) {
  final hour = now.hour;
  if (hour < 10) return MealType.breakfast;
  if (hour < 14) return MealType.lunch;
  if (hour < 17) return MealType.snack;
  return MealType.dinner;
}

// ─── Trạng thái màn hình ──────────────────────────────────────────────────────

enum _Status { input, analyzing, error, noFood, success }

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

  /// Ảnh trả từ job về bước nhập ghi chú ("Thêm ghi chú & thử lại").
  String? _localPath;

  /// Ảnh cuối cùng đã hiển thị — giữ cho màn khi job bị xoá lúc lưu xong.
  String? _lastPath;

  /// Job đã nạp vào state chỉnh sửa (một lần cho mỗi job).
  int? _appliedJob;
  int? _paywallShownFor;
  bool _leaving = false;

  String? _description;
  String? _imageKey;
  final List<EditableMealItem> _items = [];
  int _nextManualId = 0;

  // ── Chấm điểm bữa ăn (AI feature #1) ──────────────────────────────────────
  List<MealFlag> _flags = [];
  String? _comment;
  MealScore? _score;
  bool _scoring = false;
  final _scoreRunner = DebouncedRequestRunner<MealScore?>();

  // ── Chấm lai công thức + AI (contract hybrid-score) ───────────────────────
  // Điểm QUALITY (0-15) AI chấm lúc phân tích ảnh — giữ nguyên, gửi lại khi
  // chấm lại (POST /meals/score) và khi lưu (POST /meals) để QUALITY dùng
  // điểm AI thay vì suy từ flags. null nếu backend cũ/không có.
  int? _aiQuality;

  late MealType _mealType = _defaultMealType(DateTime.now());
  late DateTime _date = DateTime.now();

  bool _saving = false;
  MealSaveOperation _saveOperation = MealSaveOperation();

  /// Đã lưu xong → job nền bị xoá nhưng màn vẫn giữ giao diện kết quả cho tới
  /// khi chuyển trang xong.
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _jobNotifier = ref.read(analysisJobProvider.notifier);
    // Đang xem màn này → pill nền không cần toast "đã xong".
    _jobNotifier.resultScreenOpen = true;
    // Mở lại khi job đã xong → đánh dấu đã xem / mở paywall nếu hết lượt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onJobSettled(ref.read(analysisJobProvider));
    });
  }

  @override
  void dispose() {
    _jobNotifier.resultScreenOpen = false;
    // Không sửa provider ngay trong lúc unmount cây widget → đẩy sang microtask.
    if (!_saved) {
      final notifier = _jobNotifier;
      Future.microtask(notifier.markUnseen);
    }
    _noteCtrl.dispose();
    _noteFocus.dispose();
    _scoreRunner.dispose();
    super.dispose();
  }

  // ── Job phân tích nền ────────────────────────────────────────────────────

  /// Ảnh đang chờ phân tích (mới chụp, hoặc trả về từ job để thử lại).
  String? get _capturePath => _localPath ?? widget.imagePath;

  /// Job nền chi phối màn này: ảnh mới chụp khác ảnh của job → job cũ bị bỏ
  /// qua (sẽ bị thay khi bấm Phân tích).
  bool _usingJob(AnalysisJob? job) =>
      job != null && (_capturePath == null || job.imagePath == _capturePath);

  /// Job vừa xong trên màn này → pill thôi nhắc; hết lượt → mở paywall (một
  /// lần cho mỗi job).
  void _onJobSettled(AnalysisJob? job) {
    if (!mounted || !_usingJob(job) || job!.status == AnalysisStatus.analyzing) {
      return;
    }
    _jobNotifier.markSeen();
    if (job.error?.code == 'ai_daily_limit_exceeded' &&
        _paywallShownFor != job.id) {
      _paywallShownFor = job.id;
      showPaywall(context, PaywallReason.photoLimit);
    }
  }

  /// Nạp kết quả job thành công vào state chỉnh sửa. Gọi trong build — chỉ gán
  /// field (không setState), build ngay sau đó đọc giá trị mới.
  void _applyJobResult(AnalysisJob job) {
    _saveOperation = MealSaveOperation();
    _saved = false;
    final r = job.result!;
    _appliedJob = job.id;
    _scoreRunner.cancel();
    _scoring = false;
    _description = r.description;
    _imageKey = r.imageKey;
    _items
      ..clear()
      ..addAll(
        r.items
            .asMap()
            .entries
            .map((e) => EditableMealItem.fromAnalysis(e.value, e.key)),
      );
    _flags = r.flags;
    _comment = r.comment;
    _score = r.score;
    _aiQuality = r.quality;
    _mealType = r.mealType ?? job.mealType;
  }

  /// Gọi lại POST /meals/score (debounce ~400ms) mỗi khi user sửa/xoá/thêm
  /// món hoặc đổi loại bữa — giữ điểm cũ trong lúc chờ, bỏ qua kết quả cũ nếu
  /// đã có thay đổi mới hơn xen vào.
  void _scheduleRescore() {
    if (_items.isEmpty) {
      setState(() {
        _score = null;
        _scoring = false;
      });
      return;
    }
    setState(() => _scoring = true);
    _scoreRunner.schedule(
      request: () {
        final repo = ref.read(nutritionRepositoryProvider);
        return repo.scoreMeal(
          mealType: _mealType,
          items: _items.map((e) => e.toInput()).toList(),
          flags: _flags,
          aiQuality: _aiQuality,
        );
      },
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _score = result;
          _scoring = false;
        });
      },
      onError: (_, __) {
        if (!mounted) return;
        // Giữ điểm cũ khi rescore lỗi — chỉ tắt chỉ báo loading.
        setState(() => _scoring = false);
      },
    );
  }

  // ── Phân tích ảnh ────────────────────────────────────────────────────────

  /// Bắt đầu phân tích nền (hoặc chạy lại job lỗi với cùng ảnh + ghi chú).
  void _analyze() {
    FocusScope.of(context).unfocus();
    final job = ref.read(analysisJobProvider);
    final notifier = ref.read(analysisJobProvider.notifier);
    if (_usingJob(job)) {
      notifier.start(
        imagePath: job!.imagePath,
        note: job.note,
        mealType: job.mealType,
      );
    } else if (_capturePath != null) {
      notifier.start(
        imagePath: _capturePath!,
        note: _noteCtrl.text,
        mealType: _mealType,
      );
    }
  }

  /// Chụp lại: bỏ job (nếu đang chi phối màn) rồi về camera.
  void _retake() {
    if (_usingJob(ref.read(analysisJobProvider))) {
      ref.read(analysisJobProvider.notifier).clear();
    }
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
    final job = ref.read(analysisJobProvider);
    if (job == null) return;
    setState(() {
      _localPath = job.imagePath;
      if (_noteCtrl.text.isEmpty) _noteCtrl.text = job.note;
    });
    ref.read(analysisJobProvider.notifier).clear();
    // Ô ghi chú dựng ở lượt sau → focus (cuộn tới + mở bàn phím).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _noteFocus.requestFocus();
    });
  }

  void _onBack(_Status status) {
    switch (status) {
      case _Status.analyzing:
        _leaveWhileAnalyzing();
      case _Status.success:
        context.canPop() ? context.pop() : context.go(AppRoutes.mainHome);
      case _Status.input:
      case _Status.error:
      case _Status.noFood:
        _retake();
    }
  }

  // ── Thông báo lỗi thân thiện theo mã lỗi backend ────────────────────────

  String _friendlyErrorMessage(ApiException e) {
    switch (e.code) {
      case 'ai_daily_limit_exceeded':
        return 'Bạn đã dùng hết lượt phân tích AI hôm nay.\nLượt mới có lúc 0h, hoặc nâng cấp Pro để chụp tiếp ngay.';
      case 'invalid_image':
        return 'Ảnh không hợp lệ. Vui lòng chụp lại ảnh khác\n(JPEG/PNG/WEBP, tối đa 8MB).';
      case 'ai_not_configured':
        return 'Tính năng phân tích AI hiện chưa khả dụng.\nVui lòng thử lại sau.';
      case 'ai_analysis_failed':
        return 'AI không thể phân tích ảnh này.\nVui lòng thử lại.';
      case 'network_timeout':
        return 'Kết nối quá hạn — việc phân tích có thể mất một chút thời gian.\nVui lòng thử lại.';
      case 'network_error':
        return 'Không thể kết nối máy chủ, kiểm tra mạng và thử lại.';
      default:
        return e.friendlyMessage;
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

    setState(() {
      final edited = EditableMealItem(
        id: existing?.id ?? 'manual_${_nextManualId++}',
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
        calories: result.calories,
        proteinG: result.proteinG,
        fatG: result.fatG,
        carbsG: result.carbsG,
      );
      if (existing != null) {
        final index = _items.indexWhere((i) => i.id == existing.id);
        if (index != -1) _items[index] = edited;
      } else {
        _items.add(edited);
      }
    });
    _scheduleRescore();
  }

  void _removeItem(EditableMealItem item) {
    setState(() => _items.removeWhere((i) => i.id == item.id));
    _scheduleRescore();
  }

  // ── Chọn ngày ────────────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: 'Chọn ngày ăn',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  // ── Lưu bữa ăn ───────────────────────────────────────────────────────────

  double get _totalCalories => _items.fold(0, (s, i) => s + i.calories);
  double get _totalProtein => _items.fold(0, (s, i) => s + i.proteinG);
  double get _totalFat => _items.fold(0, (s, i) => s + i.fatG);
  double get _totalCarbs => _items.fold(0, (s, i) => s + i.carbsG);

  Future<void> _save() async {
    if (_saving || _saved || _items.isEmpty) return;
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    final date = _date;
    final mealType = _mealType;
    final items = _items.map((e) => e.toInput()).toList();
    setState(() => _saving = true);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      await _saveOperation.save(
        payload: {
          'session': generation,
          'date': '${date.year}-${date.month}-${date.day}',
          'mealType': mealType.apiValue,
          'items': items.map((e) => e.toJson()).toList(),
          'imageKey': _imageKey,
          'flags': _flags.map((e) => e.apiValue).toList(),
          'aiQuality': _aiQuality,
        },
        write: (key) async {
          await repo.addMealItems(
            date: date, mealType: mealType, items: items, source: 'AI',
            imageKey: _imageKey, flags: _flags, aiQuality: _aiQuality,
            idempotencyKey: key,
          );
          if (mounted && storage.isCurrentSession(generation)) _saved = true;
        },
        refresh: () async {
          if (!mounted || !storage.isCurrentSession(generation)) return;
          ref.invalidate(homeSummaryProvider);
          ref.invalidate(homeDayMapProvider);
          ref.invalidate(nutritionMonthProvider);
          await ref.read(nutritionDayNotifierProvider.notifier).refreshIfSelected(date);
        },
      );

      if (!mounted || !storage.isCurrentSession(generation)) return;
      // ── Lưu thành công (đường duy nhất) ──
      AppToast.success(context, 'Đã lưu bữa ăn');
      unawaited(recordMealSaved());
      // Lưu xong → bỏ job nền (pill không nhắc lại). _saved giữ giao diện kết
      // quả cho tới khi chuyển trang xong.
      _saved = true;
      ref.read(analysisJobProvider.notifier).clear();
      context.go(AppRoutes.mainHome);
    } on ApiException catch (e) {
      _showSnack(e.friendlyMessage);
    } catch (_) {
      _showSnack('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.error(context, message);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(analysisJobProvider);
    ref.listen<AnalysisJob?>(
      analysisJobProvider,
      (_, next) => _onJobSettled(next),
    );

    final usingJob = _usingJob(job);
    final path = usingJob ? job!.imagePath : (_capturePath ?? _lastPath);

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

    if (usingJob &&
        job!.status == AnalysisStatus.success &&
        job.result != null &&
        _appliedJob != job.id) {
      _applyJobResult(job);
    }

    final _Status status = _saved
        ? _Status.success
        : !usingJob
            ? _Status.input
            : switch (job!.status) {
                AnalysisStatus.analyzing => _Status.analyzing,
                AnalysisStatus.success => _Status.success,
                AnalysisStatus.noFood => _Status.noFood,
                AnalysisStatus.error => _Status.error,
              };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack(status);
      },
      child: status == _Status.success
          ? _buildSuccessScaffold(path)
          : _buildReviewScaffold(path, status, usingJob ? job : null),
    );
  }

  /// Kết quả thành công: ảnh nhỏ + danh sách món chỉnh sửa/lưu.
  Widget _buildSuccessScaffold(String path) {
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
              _buildSuccess(),
            ],
          ),
        ),
      ),
    );
  }

  /// Màn xác nhận ảnh + kết quả không thành (chưa có món để sửa): ảnh lớn,
  /// nội dung theo trạng thái, thanh hành động cố định ở đáy khi nhập ghi chú.
  Widget _buildReviewScaffold(String path, _Status status, AnalysisJob? job) {
    final isInput = status == _Status.input;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final (title, subtitle) = switch (status) {
      _Status.input || _Status.analyzing => (
          'Xác nhận ảnh',
          'Kiểm tra ảnh rõ món ăn rồi bấm Phân tích',
        ),
      _Status.noFood => ('Kết quả phân tích', 'AI chưa tìm thấy món ăn'),
      _ => ('Kết quả phân tích', 'Có lỗi khi phân tích ảnh'),
    };

    final badge = switch (status) {
      _Status.noFood => const PhotoHeroBadge(
          text: 'Không thấy món ăn',
          icon: Icons.no_food_rounded,
          color: Color(0xFF92400E),
          bg: Color(0xFFFEF3C7),
        ),
      _Status.error => const PhotoHeroBadge(
          text: 'Chưa phân tích được',
          icon: Icons.error_outline_rounded,
          color: Color(0xFF991B1B),
          bg: Color(0xFFFEE2E2),
        ),
      _ => null,
    };

    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar:
          isInput ? PhotoReviewActionBar(onAnalyze: _analyze, onRetake: _retake) : null,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF6F1FD), Colors.white],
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
                      analyzing: status == _Status.analyzing,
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
                      builder: (_, t, child) => Opacity(opacity: t, child: child),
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

  Widget _buildReviewBody(_Status status, AnalysisJob? job) {
    switch (status) {
      case _Status.input:
        return NoteInputCard(
          controller: _noteCtrl,
          focusNode: _noteFocus,
          onSubmitted: _analyze,
        );
      case _Status.analyzing:
        return AnalyzingCard(
          startedAt: job?.startedAt ?? DateTime.now(),
          onLeave: _leaveWhileAnalyzing,
        );
      case _Status.error:
        return _buildError(job?.error);
      case _Status.noFood:
        return _buildNoFood(job);
      case _Status.success:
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
          ? _friendlyErrorMessage(error)
          : 'Có lỗi xảy ra, vui lòng thử lại.',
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

  Widget _buildSuccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_description != null && _description!.isNotEmpty) ...[
          Text(
            _description!,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ResultStyle.ink,
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Bữa + ngày
        _buildMealTypeSelector(),
        _buildScoringHint(),
        const SizedBox(height: 12),
        _buildDateRow(),
        const SizedBox(height: 20),

        // Card tổng calo & dinh dưỡng
        NutritionTotalsCard(
          calories: _totalCalories,
          fatG: _totalFat,
          carbsG: _totalCarbs,
          proteinG: _totalProtein,
        ),
        const SizedBox(height: 20),

        // Chip đặc điểm bữa ăn (flags AI)
        if (_flags.isNotEmpty) ...[
          MealFlagsRow(flags: _flags),
          const SizedBox(height: 16),
        ],

        // Card chấm điểm bữa ăn (AI feature #1) — ẩn nếu chưa có điểm (hồ sơ
        // chưa đủ targets hoặc backend cũ chưa hỗ trợ).
        if (_score != null) ...[
          MealScoreCard(score: _score, comment: _comment, loading: _scoring),
          const SizedBox(height: 20),
        ],

        // Danh sách món
        _buildItemsHeader(),
        const SizedBox(height: 10),
        ..._items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildItemRow(item),
          ),
        ),
        const SizedBox(height: 6),
        _buildAddItemButton(),
        const SizedBox(height: 28),

        _buildSaveButton(),
      ],
    );
  }

  Widget _buildMealTypeSelector() {
    return Row(
      children: MealType.values.map((type) {
        final selected = type == _mealType;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: NeuChip(
            selected: selected,
            onTap: () {
              setState(() => _mealType = type);
              _scheduleRescore();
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
  /// _score cập nhật → dòng này tự cập nhật theo.
  Widget _buildScoringHint() {
    final budget = _score?.mealBudgetCalories;
    if (budget == null) return const SizedBox.shrink();
    final mealName = _kMealTypeName[_mealType]!;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Đang chấm theo $mealName · mức gợi ý ~$budget kcal',
        style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted),
      ),
    );
  }

  Widget _buildDateRow() {
    final dateStr = DateFormat('dd/MM/yyyy').format(_date);
    return GestureDetector(
      onTap: _pickDate,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_rounded, size: 16, color: ResultStyle.muted),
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

  Widget _buildItemsHeader() {
    return Text(
      'Món ăn (${_items.length})',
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
                    style: GoogleFonts.inter(fontSize: 12, color: ResultStyle.muted),
                  ),
                ],
              ),
            ),
          ),
          NeuIconButton(
            icon: Icons.delete_outline_rounded,
            size: 38,
            iconSize: 18,
            iconColor: const Color(0xFFB91C1C),
            tone: NeuTones.errorSoft,
            onPressed: () => _removeItem(item),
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

  Widget _buildSaveButton() {
    final enabled = _items.isNotEmpty && !_saving;
    return Center(
      child: NeuButton(
        onPressed: enabled ? _save : null,
        loading: _saving,
        tone: NeuTones.violetPink,
        width: 220,
        height: 54,
        child: Text('Lưu bữa ăn', style: NeuText.button16Ink),
      ),
    );
  }
}
