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

// ─── Màu cục bộ cho màn dinh dưỡng ───────────────────────────────────────────

const _kCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE9D5FF), Color(0xFFFBCFE8)],
);

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

const _kYellowGradient = LinearGradient(
  colors: [Color(0xFFFCD34D), Color(0xFFFBBF24)],
);
const _kGreenGradient = LinearGradient(
  colors: [Color(0xFF34D399), Color(0xFF22C55E)],
);

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);
const _kAccentPurple = Color(0xFF5826A8);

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

// ─── Model chỉnh sửa cục bộ cho một món (trước khi lưu) ──────────────────────

class _EditableItem {
  final String id; // key cục bộ, chỉ dùng cho ListView
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const _EditableItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory _EditableItem.fromAnalysis(FoodAnalysisItem item, int index) {
    return _EditableItem(
      id: 'ai_$index',
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
      calories: item.calories,
      proteinG: item.proteinG,
      fatG: item.fatG,
      carbsG: item.carbsG,
    );
  }

  MealItemInput toInput() => MealItemInput(
        name: name,
        quantity: quantity,
        unit: unit,
        calories: calories,
        proteinG: proteinG,
        fatG: fatG,
        carbsG: carbsG,
      );
}

// ─── Trạng thái màn hình ──────────────────────────────────────────────────────

enum _Status { input, analyzing, error, noFood, success }

const _kMaxNoteLength = 200;

/// Gợi ý chạm nhanh cho ghi chú — chạm lần nữa để bỏ.
const _kNoteHints = [
  'Ăn một nửa',
  'Phần lớn',
  'Ít đường',
  'Không đường',
  'Chiên/rán',
  'Thêm trứng',
];

const _kPhotoTips = [
  'Chụp gần, món ăn chiếm phần lớn khung hình',
  'Đủ sáng, tránh ngược sáng và bóng che',
  'Chụp chếch từ trên xuống để thấy rõ cả đĩa',
];

/// Ghi chú tách theo dấu phẩy → các mảnh đã trim, bỏ mảnh rỗng.
List<String> _noteParts(String note) =>
    note.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();

/// Thêm/bỏ [hint] trong ghi chú (so khớp không phân biệt hoa thường).
String _toggleHint(String note, String hint) {
  final parts = _noteParts(note);
  final i = parts.indexWhere((p) => p.toLowerCase() == hint.toLowerCase());
  if (i >= 0) {
    parts.removeAt(i);
  } else {
    parts.add(hint);
  }
  return parts.join(', ').characters.take(_kMaxNoteLength).toString();
}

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
  final List<_EditableItem> _items = [];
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
            .map((e) => _EditableItem.fromAnalysis(e.value, e.key)),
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

  Future<void> _openItemSheet({_EditableItem? existing}) async {
    final result = await showModalBottomSheet<MealItemInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LocalMealItemSheet(existing: existing),
    );
    if (result == null || !mounted) return;

    setState(() {
      final edited = _EditableItem(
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

  void _removeItem(_EditableItem item) {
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
      _Status.noFood => const _HeroBadge(
          text: 'Không thấy món ăn',
          icon: Icons.no_food_rounded,
          color: Color(0xFF92400E),
          bg: Color(0xFFFEF3C7),
        ),
      _Status.error => const _HeroBadge(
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
          isInput ? _ReviewActionBar(onAnalyze: _analyze, onRetake: _retake) : null,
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
                    _ReviewHeader(
                      title: title,
                      subtitle: subtitle,
                      onBack: () => _onBack(status),
                    ),
                    const SizedBox(height: 16),
                    _PhotoHero(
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
        return _buildNoteInput();
      case _Status.analyzing:
        return _AnalyzingCard(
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
            g: _kCardGradient,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: pickedImage(path, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  // ── Ghi chú cho AI ───────────────────────────────────────────────────────

  Widget _buildNoteInput() {
    // Chiều cao khung theo text scale hệ thống để 3 dòng không tràn ra ngoài.
    const noteLines = 3;
    final lineHeight = MediaQuery.textScalerOf(context).scale(14) * 1.35;
    final shellHeight = lineHeight * noteLines + 40;

    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _kPurpleGradient,
                ),
                child: const Icon(Icons.edit_note_rounded,
                    size: 20, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ghi chú cho AI',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9E1F7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Không bắt buộc',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF7C6F99),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Ghi những gì ảnh không thể hiện: khẩu phần, cách chế biến, lượng đường, nguyên liệu bị che…',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.45,
              color: _kMuted,
            ),
          ),
          const SizedBox(height: 12),

          // Gợi ý chạm nhanh — chạm lần nữa để bỏ.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _noteCtrl,
            builder: (context, value, _) {
              final picked =
                  _noteParts(value.text).map((p) => p.toLowerCase()).toSet();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hint in _kNoteHints)
                    _buildHintChip(hint, picked.contains(hint.toLowerCase())),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          Stack(
            children: [
              NeuInsetShell(
                main: true,
                height: shellHeight,
                radius: 18,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 26),
                child: TextField(
                  controller: _noteCtrl,
                  focusNode: _noteFocus,
                  minLines: noteLines,
                  maxLines: noteLines,
                  maxLength: _kMaxNoteLength,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _analyze(),
                  style:
                      GoogleFonts.inter(fontSize: 14, height: 1.35, color: _kInk),
                  buildCounter: (_,
                          {required currentLength,
                          required isFocused,
                          maxLength}) =>
                      null,
                  cursorColor: const Color(0xFF7B5EA7),
                  decoration: neuBareInputDecoration(
                    hintMaxLines: noteLines,
                    hintText:
                        'VD: tô đặc biệt thêm bò viên, ăn một nửa, trà sữa 50% đường…',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.35,
                      color: const Color(0xFFA9A3B8),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                bottom: 9,
                child: IgnorePointer(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _noteCtrl,
                    builder: (context, value, child) {
                      final length = value.text.characters.length;
                      return Text(
                        '$length/$_kMaxNoteLength',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: length >= _kMaxNoteLength
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFF9A93AB),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHintChip(String hint, bool on) {
    return NeuChip(
      selected: on,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: () {
        final next = _toggleHint(_noteCtrl.text, hint);
        _noteCtrl.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            on ? Icons.check_rounded : Icons.add_rounded,
            size: 14,
            color: on ? _kAccentPurple : const Color(0xFF8B7FA8),
          ),
          const SizedBox(width: 4),
          Text(
            hint,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: on ? const Color(0xFF3B1F73) : const Color(0xFF4B4560),
            ),
          ),
        ],
      ),
    );
  }

  // ── Kết quả không thành ──────────────────────────────────────────────────

  Widget _buildError(ApiException? error) {
    final limit = error?.code == 'ai_daily_limit_exceeded';
    final offline =
        error?.code == 'network_error' || error?.code == 'network_timeout';
    return _OutcomeCard(
      tone: _OutcomeTone.error,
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
          ? _OutcomeAction(
              label: 'Nâng cấp Pro',
              icon: Icons.workspace_premium_rounded,
              onPressed: () => showPaywall(context, PaywallReason.photoLimit),
            )
          : _OutcomeAction(
              label: 'Thử lại',
              icon: Icons.refresh_rounded,
              onPressed: _analyze,
            ),
      secondary: _OutcomeAction(
        label: 'Chụp lại',
        icon: Icons.photo_camera_rounded,
        onPressed: _retake,
      ),
    );
  }

  Widget _buildNoFood(AnalysisJob? job) {
    final saw = job?.result?.description;
    return _OutcomeCard(
      tone: _OutcomeTone.warn,
      icon: Icons.no_food_rounded,
      title: 'Không thấy món ăn trong ảnh',
      message:
          'AI chưa nhận ra đồ ăn hay thức uống nào. Hãy chụp lại, hoặc thêm ghi chú mô tả món rồi thử lại.',
      aiSaw: (saw != null && saw.isNotEmpty) ? saw : null,
      showTips: true,
      primary: _OutcomeAction(
        label: 'Chụp lại',
        icon: Icons.photo_camera_rounded,
        onPressed: _retake,
      ),
      secondary: _OutcomeAction(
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
              color: _kInk,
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
        _buildNutritionCard(),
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
        style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
      ),
    );
  }

  Widget _buildDateRow() {
    final dateStr = DateFormat('dd/MM/yyyy').format(_date);
    return GestureDetector(
      onTap: _pickDate,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_rounded, size: 16, color: _kMuted),
          const SizedBox(width: 8),
          Text(
            dateStr,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: _kInk,
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.keyboard_arrow_down_rounded,
              size: 18, color: _kMuted),
        ],
      ),
    );
  }

  Widget _buildNutritionCard() {
    return NeuCard(
      raised: true,
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Calo & dinh dưỡng',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _kInk,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(flex: 4, child: _buildCalorieCard()),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: _buildMacroColumn()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalorieCard() {
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: _kPurpleGradient,
            ),
            child: const Icon(Icons.bolt, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 10),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: _totalCalories.toStringAsFixed(0),
                  style: GoogleFonts.inter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: _kInk,
                  ),
                ),
                TextSpan(
                  text: ' kcal',
                  style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text('Calo', style: GoogleFonts.inter(fontSize: 12, color: _kMuted)),
        ],
      ),
    );
  }

  Widget _buildMacroColumn() {
    final macros = [
      _MacroData(
        label: 'Chất béo',
        value: '${_totalFat.toStringAsFixed(0)}g',
        gradient: _kYellowGradient,
        icon: Icons.water_drop_rounded,
      ),
      _MacroData(
        label: 'Tinh bột',
        value: '${_totalCarbs.toStringAsFixed(0)}g',
        gradient: _kGreenGradient,
        icon: Icons.grain_rounded,
      ),
      _MacroData(
        label: 'Protein',
        value: '${_totalProtein.toStringAsFixed(0)}g',
        gradient: _kYellowGradient,
        icon: Icons.fitness_center_rounded,
      ),
    ];

    return Column(
      children: macros
          .map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildMacroRow(m),
            ),
          )
          .toList(),
    );
  }

  Widget _buildMacroRow(_MacroData m) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration:
              BoxDecoration(shape: BoxShape.circle, gradient: m.gradient),
          child: Icon(m.icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.value,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            Text(m.label,
                style: GoogleFonts.inter(fontSize: 11, color: _kMuted)),
          ],
        ),
      ],
    );
  }

  Widget _buildItemsHeader() {
    return Text(
      'Món ăn (${_items.length})',
      style: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: _kInk,
      ),
    );
  }

  Widget _buildItemRow(_EditableItem item) {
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
                      color: _kInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (qtyStr.isNotEmpty) qtyStr,
                      '${item.calories.toStringAsFixed(0)} kcal',
                    ].join(' · '),
                    style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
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
          const Icon(Icons.add_rounded, color: _kInk, size: 20),
          const SizedBox(width: 6),
          Text(
            'Thêm món',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _kInk,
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

// ─── Bottom sheet chỉnh sửa 1 món (cục bộ, không gọi API) ───────────────────

class _LocalMealItemSheet extends StatefulWidget {
  final _EditableItem? existing;

  const _LocalMealItemSheet({this.existing});

  @override
  State<_LocalMealItemSheet> createState() => _LocalMealItemSheetState();
}

class _LocalMealItemSheetState extends State<_LocalMealItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _nameCtrl.text = item.name;
      if (item.quantity != null) {
        _quantityCtrl.text = _fmtNum(item.quantity!);
      }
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

  String? _macroValidator(String? v, double max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Bắt buộc';
    final n = double.tryParse(t.replaceAll(',', '.'));
    if (n == null) return 'Không hợp lệ';
    if (n < 0 || n > max) return '0 – ${max.toStringAsFixed(0)}';
    return null;
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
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
    Navigator.of(context).pop(input);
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
                    _isEdit ? 'Sửa món' : 'Thêm món',
                    style: GoogleFonts.baloo2(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _kInk,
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
                    style: GoogleFonts.inter(fontSize: 14, color: _kInk),
                    hintStyle: GoogleFonts.inter(
                        fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                final n =
                                    double.tryParse(t.replaceAll(',', '.'));
                                if (n == null) return 'Không hợp lệ';
                                if (n <= 0 || n > 10000) return '0 < x ≤ 10000';
                                return null;
                              },
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 5000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.done,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  NeuButton(
                    onPressed: _submit,
                    tone: NeuTones.violetPink,
                    height: 52,
                    child: Text(_isEdit ? 'Lưu thay đổi' : 'Thêm món',
                        style: NeuText.button16Ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nhãn nút 1 dòng: tự thu nhỏ thay vì xuống dòng khi text scale lớn. [icon]
/// (nếu có) đứng trước chữ; nút đặc tự ép icon sang màu trắng.
class _ButtonLabel extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? iconColor;
  const _ButtonLabel(this.text, {this.icon, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: NeuText.button16Ink),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: icon == null
          ? label
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 6),
                Flexible(child: label),
              ],
            ),
    );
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

// ─── Màn xác nhận ảnh ─────────────────────────────────────────────────────────

/// Header màn xác nhận ảnh: nút lùi (44px) + tiêu đề + phụ đề.
class _ReviewHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onBack;

  const _ReviewHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        NeuIconButton(
          icon: Icons.arrow_back_rounded,
          size: 44,
          iconSize: 22,
          iconColor: _kInk,
          tooltip: 'Quay lại',
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.baloo2(
                  fontSize: 20,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: _kInk,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroBadge {
  final String text;
  final IconData icon;
  final Color color;
  final Color bg;

  const _HeroBadge({
    required this.text,
    required this.icon,
    required this.color,
    required this.bg,
  });
}

/// Ảnh lớn có viền gradient; khi phân tích: phủ mờ + vệt quét sáng chạy dọc.
class _PhotoHero extends StatelessWidget {
  final String path;
  final bool analyzing;
  final _HeroBadge? badge;

  const _PhotoHero({
    required this.path,
    required this.analyzing,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 11,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          gradient: _kCardGradient,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Color(0xE6FFFFFF),
              offset: Offset(-6, -6),
              blurRadius: 14,
            ),
            BoxShadow(
              color: Color(0x2E7C3AED),
              offset: Offset(8, 10),
              blurRadius: 22,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFFEDE7F6)),
              Semantics(
                image: true,
                label: 'Ảnh món ăn',
                child: pickedImage(path, fit: BoxFit.cover),
              ),
              if (badge != null)
                Positioned(left: 12, top: 12, child: _buildBadge(badge!)),
              if (analyzing) const _ScanOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(_HeroBadge b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: b.bg,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            offset: Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(b.icon, size: 15, color: b.color),
          const SizedBox(width: 5),
          Text(
            b.text,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: b.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lớp phủ khi AI đang phân tích: phủ mờ, vệt quét sáng chạy từ trên xuống
/// (1.8s + nghỉ 0.2s, lặp) và nhãn "AI đang phân tích". Giảm chuyển động →
/// bỏ vệt quét, chỉ còn lớp phủ + nhãn tĩnh.
class _ScanOverlay extends StatefulWidget {
  const _ScanOverlay();

  @override
  State<_ScanOverlay> createState() => _ScanOverlayState();
}

class _ScanOverlayState extends State<_ScanOverlay>
    with SingleTickerProviderStateMixin {
  static const _bandFraction = 0.38;

  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0x472B2440)),
        if (!reduceMotion)
          ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, c) {
                final bandH = c.maxHeight * _bandFraction;
                return AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    // 90% đầu chu kỳ quét xuống (easeInOut), 10% cuối nghỉ.
                    final p = Curves.easeInOut
                        .transform((_ctrl.value / 0.9).clamp(0.0, 1.0));
                    final top = -bandH + p * (c.maxHeight + bandH);
                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: top,
                          height: bandH,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00A78BFA), Color(0x80C4B5FD)],
                              ),
                              border: Border(
                                bottom: BorderSide(
                                  color: Color(0xF2FFFFFF),
                                  width: 2,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0xE6C4B5FD),
                                  offset: Offset(0, 10),
                                  blurRadius: 18,
                                  spreadRadius: -6,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xEBFFFFFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!reduceMotion) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF7C3AED),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      'AI đang phân tích',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _kAccentPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thanh hành động cố định ở đáy màn xác nhận ảnh: Chụp lại + Phân tích.
class _ReviewActionBar extends StatelessWidget {
  final VoidCallback onAnalyze;
  final VoidCallback onRetake;

  const _ReviewActionBar({required this.onAnalyze, required this.onRetake});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Color(0xF0FFFFFF), Colors.white],
          stops: [0, 0.3, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: NeuButton(
                      onPressed: onRetake,
                      tone: NeuTones.secondaryButton,
                      height: 52,
                      child: const _ButtonLabel(
                        'Chụp lại',
                        icon: Icons.photo_camera_rounded,
                        iconColor: _kAccentPurple,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: NeuButton(
                      onPressed: onAnalyze,
                      tone: NeuTones.violetPink,
                      height: 52,
                      child: const _ButtonLabel(
                        'Phân tích',
                        icon: Icons.auto_awesome_rounded,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Kết quả không thành (không thấy món / lỗi) ───────────────────────────────

enum _OutcomeTone { warn, error }

class _OutcomeAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const _OutcomeAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
}

/// Lý do + mẹo chụp + hành động tiếp theo.
class _OutcomeCard extends StatelessWidget {
  final _OutcomeTone tone;
  final IconData icon;
  final String title;
  final String message;
  final String? aiSaw;
  final bool showTips;
  final _OutcomeAction primary;
  final _OutcomeAction secondary;

  const _OutcomeCard({
    required this.tone,
    required this.icon,
    required this.title,
    required this.message,
    this.aiSaw,
    this.showTips = false,
    required this.primary,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final (fg, gradient) = switch (tone) {
      _OutcomeTone.warn => (
          const Color(0xFFB45309),
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
          ),
        ),
      _OutcomeTone.error => (
          const Color(0xFFB91C1C),
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFCA5A5), Color(0xFFEF4444)],
          ),
        ),
    };

    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, gradient: gradient),
                  child: Icon(icon, size: 24, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: _kInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.5,
                          color: _kMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (aiSaw != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: Colors.white,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(color: fg, child: const SizedBox(width: 3)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(9, 10, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI THẤY TRONG ẢNH',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: fg,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                aiSaw!,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: const Color(0xFF3F3A52),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (showTips) ...[
            const SizedBox(height: 14),
            Text(
              'MẸO CHỤP ĐỂ AI NHẬN RA MÓN',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: _kMuted,
              ),
            ),
            const SizedBox(height: 8),
            for (final tip in _kPhotoTips)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.check_circle_rounded,
                          size: 17, color: Color(0xFF8B5CF6)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.4,
                          color: const Color(0xFF3F3A52),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          NeuButton(
            onPressed: primary.onPressed,
            tone: NeuTones.violetPink,
            height: 50,
            child: _ButtonLabel(primary.label, icon: primary.icon),
          ),
          const SizedBox(height: 10),
          NeuButton(
            onPressed: secondary.onPressed,
            tone: NeuTones.secondaryButton,
            height: 48,
            depth: NeuDepth.m,
            child: _ButtonLabel(
              secondary.label,
              icon: secondary.icon,
              iconColor: _kAccentPurple,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Đang phân tích ───────────────────────────────────────────────────────────

const _kAnalyzeSteps = [
  (0, 'Nhận diện món ăn trong ảnh'),
  (3500, 'Ước lượng khẩu phần'),
  (7500, 'Tính calo & chấm điểm bữa ăn'),
];

/// Các bước phân tích — ước theo thời gian (API không báo tiến độ thật), tính
/// từ lúc job bắt đầu nên mở lại màn giữa chừng vẫn đúng bước.
class _AnalyzingCard extends StatefulWidget {
  final DateTime startedAt;
  final VoidCallback onLeave;

  const _AnalyzingCard({required this.startedAt, required this.onLeave});

  @override
  State<_AnalyzingCard> createState() => _AnalyzingCardState();
}

class _AnalyzingCardState extends State<_AnalyzingCard> {
  Timer? _timer;
  int _current = 0;

  int _stepAt(Duration elapsed) {
    var c = 0;
    for (var i = 0; i < _kAnalyzeSteps.length; i++) {
      if (elapsed.inMilliseconds >= _kAnalyzeSteps[i].$1) c = i;
    }
    return c;
  }

  @override
  void initState() {
    super.initState();
    _current = _stepAt(DateTime.now().difference(widget.startedAt));
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final next = _stepAt(DateTime.now().difference(widget.startedAt));
      if (next != _current && mounted) setState(() => _current = next);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI đang phân tích món ăn…',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Thường mất 5–15 giây.',
                  style: GoogleFonts.inter(fontSize: 12.5, color: _kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Column(
              children: [
                for (var i = 0; i < _kAnalyzeSteps.length; i++)
                  _buildStep(i, reduceMotion),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline_rounded,
                      size: 17, color: Color(0xFF7C3AED)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bạn có thể rời màn này — AI vẫn chạy nền và báo khi xong.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      height: 1.45,
                      color: const Color(0xFF4B4560),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          NeuButton(
            onPressed: widget.onLeave,
            tone: NeuTones.secondaryButton,
            height: 46,
            depth: NeuDepth.m,
            child: Text('Về trang chủ', style: NeuText.button16Ink),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(int i, bool reduceMotion) {
    final done = i < _current;
    final active = i == _current;
    return Opacity(
      opacity: done || active ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done
                    ? _kGreenGradient
                    : active
                        ? _kPurpleGradient
                        : null,
                color: done || active ? null : const Color(0xFFE4DDF0),
              ),
              alignment: Alignment.center,
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 16, color: Colors.white)
                  : active
                      ? (reduceMotion
                          ? const Icon(Icons.more_horiz_rounded,
                              size: 16, color: Colors.white)
                          : const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ))
                      : Text(
                          '${i + 1}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF8B7FA8),
                          ),
                        ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _kAnalyzeSteps[i].$2,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: _kInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Data class cho macro ─────────────────────────────────────────────────────

class _MacroData {
  final String label;
  final String value;
  final LinearGradient gradient;
  final IconData icon;

  const _MacroData({
    required this.label,
    required this.value,
    required this.gradient,
    required this.icon,
  });
}
