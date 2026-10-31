import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_messages.dart';
import '../data/models/api_response.dart';
import '../data/models/food_analysis.dart';
import '../data/models/meal_entry.dart';
import '../utils/debounced_request_runner.dart';
import '../utils/meal_save_operation.dart';
import '../utils/review_prompt.dart';
import '../widgets/nutrition_result/editable_meal_item.dart';
import 'analysis_job_provider.dart';
import 'auth_provider.dart';
import 'nutrition_actions.dart';

/// Suy ra loại bữa mặc định theo giờ local hiện tại.
MealType defaultMealType(DateTime now) {
  final hour = now.hour;
  if (hour < 10) return MealType.breakfast;
  if (hour < 14) return MealType.lunch;
  if (hour < 17) return MealType.snack;
  return MealType.dinner;
}

/// Thông báo lỗi thân thiện theo mã lỗi backend của bước phân tích ảnh.
String friendlyAnalysisError(ApiException e) {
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
      return AppMessages.networkError;
    default:
      return e.friendlyMessage;
  }
}

/// Trạng thái hiển thị của màn kết quả.
enum ResultStatus { input, analyzing, error, noFood, success }

/// Việc một lần mà UI cần làm (toast / điều hướng / paywall).
enum NutritionResultEvent {
  /// Job vừa xong với lỗi hết lượt → mở paywall (một lần cho mỗi job).
  paywall,

  /// Lưu thành công → toast + về Home.
  saved,

  /// Lưu lỗi → toast lỗi với [NutritionResultState.eventMessage].
  saveFailed,
}

@immutable
class NutritionResultState {
  /// Ảnh truyền từ màn camera (null = mở từ pill).
  final String? imagePath;

  /// Ảnh trả từ job về bước nhập ghi chú ("Thêm ghi chú & thử lại").
  final String? localPath;

  /// Bản sao [analysisJobProvider] — nguồn duy nhất để màn dựng.
  final AnalysisJob? job;

  final String? description;
  final List<EditableMealItem> items;
  final List<MealFlag> flags;
  final String? comment;
  final MealScore? score;
  final bool scoring;
  final MealType mealType;
  final DateTime date;
  final bool saving;

  /// Đã lưu xong → giữ giao diện kết quả cho tới khi chuyển trang xong.
  final bool saved;

  final NutritionResultEvent? event;
  final String? eventMessage;
  final int eventSeq;

  const NutritionResultState({
    required this.imagePath,
    required this.localPath,
    required this.job,
    required this.description,
    required this.items,
    required this.flags,
    required this.comment,
    required this.score,
    required this.scoring,
    required this.mealType,
    required this.date,
    required this.saving,
    required this.saved,
    required this.event,
    required this.eventMessage,
    required this.eventSeq,
  });

  /// Ảnh đang chờ phân tích (mới chụp, hoặc trả về từ job để thử lại).
  String? get capturePath => localPath ?? imagePath;

  /// Job nền chi phối màn này: ảnh mới chụp khác ảnh của job → job cũ bị bỏ qua.
  bool get usingJob =>
      job != null && (capturePath == null || job!.imagePath == capturePath);

  AnalysisJob? get activeJob => usingJob ? job : null;

  ResultStatus get status => saved
      ? ResultStatus.success
      : !usingJob
          ? ResultStatus.input
          : switch (job!.status) {
              AnalysisStatus.analyzing => ResultStatus.analyzing,
              AnalysisStatus.success => ResultStatus.success,
              AnalysisStatus.noFood => ResultStatus.noFood,
              AnalysisStatus.error => ResultStatus.error,
            };

  double get totalCalories => items.fold(0, (s, i) => s + i.calories);
  double get totalProtein => items.fold(0, (s, i) => s + i.proteinG);
  double get totalFat => items.fold(0, (s, i) => s + i.fatG);
  double get totalCarbs => items.fold(0, (s, i) => s + i.carbsG);
}

final nutritionResultProvider = NotifierProvider.autoDispose
    .family<NutritionResultNotifier, NutritionResultState, String?>(
        NutritionResultNotifier.new);

/// Logic màn kết quả phân tích: chi phối bởi job nền, chỉnh món, chấm điểm lại,
/// lưu có idempotency. Toast / điều hướng / paywall do màn hình làm theo
/// [NutritionResultState.event].
class NutritionResultNotifier
    extends AutoDisposeFamilyNotifier<NutritionResultState, String?> {
  bool _alive = true;
  final _scoreRunner = DebouncedRequestRunner<MealScore?>();

  String? _localPath;
  AnalysisJob? _job;

  /// Job đã nạp vào state chỉnh sửa (một lần cho mỗi job).
  int? _appliedJob;
  int? _paywallShownFor;

  String? _description;
  String? _imageKey;
  final List<EditableMealItem> _items = [];
  int _nextManualId = 0;

  List<MealFlag> _flags = [];
  String? _comment;
  MealScore? _score;
  bool _scoring = false;

  /// Điểm QUALITY (0-15) AI chấm lúc phân tích ảnh — giữ nguyên, gửi lại khi
  /// chấm lại và khi lưu. null nếu backend cũ/không có.
  int? _aiQuality;

  late MealType _mealType;
  late DateTime _date;

  bool _saving = false;
  MealSaveOperation _saveOperation = MealSaveOperation();
  bool _saved = false;

  int _seq = 0;

  /// Đã lưu xong chưa — màn đọc khi dispose để quyết định hiện lại pill.
  bool get saved => _saved;

  @override
  NutritionResultState build(String? arg) {
    _mealType = defaultMealType(DateTime.now());
    _date = DateTime.now();
    ref.onDispose(() {
      _alive = false;
      _scoreRunner.dispose();
    });
    _job = ref.read(analysisJobProvider);
    _applyIfNeeded();
    ref.listen<AnalysisJob?>(analysisJobProvider, (_, next) {
      _job = next;
      _applyIfNeeded();
      _publish(_settle());
    });
    return _snapshot();
  }

  NutritionResultState _snapshot([NutritionResultEvent? event, String? message]) =>
      NutritionResultState(
        imagePath: arg,
        localPath: _localPath,
        job: _job,
        description: _description,
        items: List.unmodifiable(_items),
        flags: List.unmodifiable(_flags),
        comment: _comment,
        score: _score,
        scoring: _scoring,
        mealType: _mealType,
        date: _date,
        saving: _saving,
        saved: _saved,
        event: event,
        eventMessage: event == null ? null : message,
        eventSeq: event == null ? _seq : ++_seq,
      );

  void _publish([NutritionResultEvent? event, String? message]) {
    if (_alive) state = _snapshot(event, message);
  }

  String? get _capturePath => _localPath ?? arg;

  bool _usingJob(AnalysisJob? job) =>
      job != null && (_capturePath == null || job.imagePath == _capturePath);

  // ── Job phân tích nền ────────────────────────────────────────────────────

  /// Mở lại khi job đã xong (gọi sau khung hình đầu của màn).
  void onJobSettled() {
    if (!_alive) return;
    final event = _settle();
    if (event != null) _publish(event);
  }

  /// Job vừa xong trên màn này → pill thôi nhắc; hết lượt → paywall (một lần
  /// cho mỗi job).
  NutritionResultEvent? _settle() {
    final job = _job;
    if (!_alive || !_usingJob(job) || job!.status == AnalysisStatus.analyzing) {
      return null;
    }
    ref.read(analysisJobProvider.notifier).markSeen();
    if (job.error?.code == 'ai_daily_limit_exceeded' && _paywallShownFor != job.id) {
      _paywallShownFor = job.id;
      return NutritionResultEvent.paywall;
    }
    return null;
  }

  /// Nạp kết quả job thành công vào state chỉnh sửa (một lần cho mỗi job).
  void _applyIfNeeded() {
    final job = _job;
    if (!_usingJob(job) ||
        job!.status != AnalysisStatus.success ||
        job.result == null ||
        _appliedJob == job.id) {
      return;
    }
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

  /// Bắt đầu phân tích nền (hoặc chạy lại job lỗi với cùng ảnh + ghi chú).
  void analyze(String note) {
    if (!_alive) return;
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
        note: note,
        mealType: _mealType,
      );
    }
  }

  /// Chụp lại: bỏ job nếu đang chi phối màn (điều hướng do màn làm).
  void discardJob() {
    if (_usingJob(ref.read(analysisJobProvider))) {
      ref.read(analysisJobProvider.notifier).clear();
    }
  }

  /// "Không thấy món": trả ảnh về bước nhập. Trả ghi chú cũ của job (null nếu
  /// không còn job).
  String? restoreToInput() {
    final job = ref.read(analysisJobProvider);
    if (job == null || !_alive) return null;
    _localPath = job.imagePath;
    _publish();
    ref.read(analysisJobProvider.notifier).clear();
    return job.note;
  }

  // ── Chỉnh sửa ────────────────────────────────────────────────────────────

  void setMealType(MealType type) {
    if (!_alive) return;
    _mealType = type;
    _publish();
    _scheduleRescore();
  }

  void setDate(DateTime date) {
    if (!_alive) return;
    _date = date;
    _publish();
  }

  /// Thêm món mới ([existingId] == null) hoặc thay món có id [existingId].
  void upsertItem(MealItemInput result, {String? existingId}) {
    if (!_alive) return;
    final edited = EditableMealItem(
      id: existingId ?? 'manual_${_nextManualId++}',
      name: result.name,
      quantity: result.quantity,
      unit: result.unit,
      calories: result.calories,
      proteinG: result.proteinG,
      fatG: result.fatG,
      carbsG: result.carbsG,
    );
    if (existingId != null) {
      final index = _items.indexWhere((i) => i.id == existingId);
      if (index != -1) _items[index] = edited;
    } else {
      _items.add(edited);
    }
    _publish();
    _scheduleRescore();
  }

  void removeItem(String id) {
    if (!_alive) return;
    _items.removeWhere((i) => i.id == id);
    _publish();
    _scheduleRescore();
  }

  /// Gọi lại POST /meals/score (debounce ~400ms) mỗi khi user sửa/xoá/thêm
  /// món hoặc đổi loại bữa — giữ điểm cũ trong lúc chờ, bỏ qua kết quả cũ nếu
  /// đã có thay đổi mới hơn xen vào.
  void _scheduleRescore() {
    if (_items.isEmpty) {
      // Huỷ lần chấm đang chờ/đang bay, không thì điểm cũ hiện lại khi đã hết món.
      _scoreRunner.cancel();
      _score = null;
      _scoring = false;
      _publish();
      return;
    }
    _scoring = true;
    _publish();
    _scoreRunner.schedule(
      request: () {
        return ref.read(nutritionActionsProvider).scoreMeal(
          mealType: _mealType,
          items: _items.map((e) => e.toInput()).toList(),
          flags: _flags,
          aiQuality: _aiQuality,
        );
      },
      onResult: (result) {
        if (!_alive) return;
        _score = result;
        _scoring = false;
        _publish();
      },
      onError: (_, __) {
        if (!_alive) return;
        // Giữ điểm cũ khi rescore lỗi — chỉ tắt chỉ báo loading.
        _scoring = false;
        _publish();
      },
    );
  }

  // ── Lưu bữa ăn ───────────────────────────────────────────────────────────

  Future<void> save() async {
    if (!_alive || _saving || _saved || _items.isEmpty) return;
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    final date = _date;
    final mealType = _mealType;
    final items = _items.map((e) => e.toInput()).toList();
    _saving = true;
    _publish();
    NutritionResultEvent? event;
    String? message;
    try {
      final actions = ref.read(nutritionActionsProvider);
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
          await actions.addMealItems(
            date: date, mealType: mealType, items: items, source: 'AI',
            imageKey: _imageKey, flags: _flags, aiQuality: _aiQuality,
            idempotencyKey: key,
          );
          if (_alive && storage.isCurrentSession(generation)) _saved = true;
        },
        refresh: () async {
          if (!_alive || !storage.isCurrentSession(generation)) return;
          await actions.refreshAfterChange(date);
        },
      );

      if (!_alive || !storage.isCurrentSession(generation)) return;
      // ── Lưu thành công (đường duy nhất) ──
      unawaited(recordMealSaved());
      // Lưu xong → bỏ job nền (pill không nhắc lại). _saved giữ giao diện kết
      // quả cho tới khi chuyển trang xong.
      _saved = true;
      ref.read(analysisJobProvider.notifier).clear();
      event = NutritionResultEvent.saved;
    } on ApiException catch (e) {
      if (_alive) {
        event = NutritionResultEvent.saveFailed;
        message = e.friendlyMessage;
      }
    } catch (_) {
      if (_alive) {
        event = NutritionResultEvent.saveFailed;
        message = AppMessages.genericError;
      }
    } finally {
      _saving = false;
      _publish(event, message);
    }
  }
}
