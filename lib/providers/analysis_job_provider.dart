import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_messages.dart';
import '../data/models/api_response.dart';
import '../data/models/food_analysis.dart';
import '../data/models/meal_entry.dart';
import '../utils/image_compress.dart';
import 'nutrition_provider.dart';
import 'subscription_provider.dart';

// ── Job phân tích ảnh chạy NỀN ────────────────────────────────────────────────
//
// Job sống ngoài màn kết quả nên user rời màn (về trang chủ, xem thống kê...)
// thì AI vẫn chạy và kết quả không mất. AnalysisIndicator (pill nổi trong
// MainShell) theo dõi provider này khi user ở màn khác.
// Provider KHÔNG autoDispose → job sống suốt phiên; đăng xuất thì gọi
// [AnalysisJobNotifier.clear].

enum AnalysisStatus { analyzing, success, noFood, error }

class AnalysisJob {
  /// Tăng dần mỗi lần start — dùng để biết kết quả/hiệu ứng đã áp dụng chưa.
  final int id;
  final String imagePath;
  final String note;
  final MealType mealType;
  final AnalysisStatus status;
  final FoodAnalysisResult? result;
  final ApiException? error;
  final DateTime startedAt;

  /// User đã xem kết quả trên màn kết quả (pill thôi hiện).
  final bool seen;

  const AnalysisJob({
    required this.id,
    required this.imagePath,
    required this.note,
    required this.mealType,
    required this.status,
    required this.startedAt,
    this.result,
    this.error,
    this.seen = false,
  });

  AnalysisJob copyWith({
    AnalysisStatus? status,
    FoodAnalysisResult? result,
    ApiException? error,
    bool? seen,
  }) {
    return AnalysisJob(
      id: id,
      imagePath: imagePath,
      note: note,
      mealType: mealType,
      status: status ?? this.status,
      startedAt: startedAt,
      result: result ?? this.result,
      error: error ?? this.error,
      seen: seen ?? this.seen,
    );
  }
}

final analysisJobProvider =
    NotifierProvider<AnalysisJobNotifier, AnalysisJob?>(AnalysisJobNotifier.new);

class AnalysisJobNotifier extends Notifier<AnalysisJob?> {
  int _nextId = 1;

  /// true khi màn kết quả đang mở — pill không cần toast "đã xong" lúc đó.
  /// Không phải state: chỉ để pill đọc, không cần rebuild.
  bool resultScreenOpen = false;

  @override
  AnalysisJob? build() => null;

  /// Bắt đầu (hoặc chạy lại) phân tích. Job cũ (nếu có) bị thay — kết quả của
  /// job cũ về sau sẽ bị bỏ qua.
  void start({
    required String imagePath,
    required String note,
    required MealType mealType,
  }) {
    final id = _nextId++;
    state = AnalysisJob(
      id: id,
      imagePath: imagePath,
      note: note,
      mealType: mealType,
      status: AnalysisStatus.analyzing,
      startedAt: DateTime.now(),
    );
    _run(id);
  }

  Future<void> _run(int id) async {
    final job = state;
    if (job == null || job.id != id) return;
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      final uploadPath = await compressImageForUpload(job.imagePath);
      final result = await repo.analyzeImage(
        uploadPath,
        note: job.note,
        mealType: job.mealType,
      );
      // Cập nhật "còn x lượt" (hồ sơ, trang Pro) — chạy ngầm, không chờ.
      ref.read(entitlementsProvider.notifier).refresh();
      _finish(
        id,
        (cur) => cur.copyWith(
          status: result.food ? AnalysisStatus.success : AnalysisStatus.noFood,
          result: result,
        ),
      );
    } on ApiException catch (e) {
      if (e.code == 'ai_daily_limit_exceeded') {
        ref.read(entitlementsProvider.notifier).markExhausted(AiFeature.photo);
      }
      _finish(id, (cur) => cur.copyWith(status: AnalysisStatus.error, error: e));
    } catch (_) {
      _finish(
        id,
        (cur) => cur.copyWith(
          status: AnalysisStatus.error,
          error: const ApiException(
            code: 'unknown_error',
            message: AppMessages.genericError,
          ),
        ),
      );
    }
  }

  /// Chỉ áp dụng nếu job vẫn là job [id] (chưa bị thay/xoá).
  void _finish(int id, AnalysisJob Function(AnalysisJob cur) patch) {
    final cur = state;
    if (cur == null || cur.id != id) return;
    state = patch(cur);
  }

  /// User đã xem kết quả → pill thôi nhắc.
  void markSeen() {
    final cur = state;
    if (cur != null && !cur.seen && cur.status != AnalysisStatus.analyzing) {
      state = cur.copyWith(seen: true);
    }
  }

  /// Bỏ job (lưu xong, chụp lại, đăng xuất). Kết quả đang chờ của job bị bỏ.
  /// Rời màn kết quả mà chưa lưu → hiện lại pill (kết quả đã tốn 1 lượt AI).
  void markUnseen() {
    final cur = state;
    if (cur != null && cur.seen && cur.status == AnalysisStatus.success) {
      state = cur.copyWith(seen: false);
    }
  }

  void clear() {
    state = null;
  }
}
