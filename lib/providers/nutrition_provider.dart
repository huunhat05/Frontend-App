import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/daily_nutrition.dart';
import '../data/models/meal_entry.dart';
import '../data/repositories/nutrition_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';
import 'home_provider.dart';
import '../utils/meal_save_operation.dart';

part 'nutrition_provider.g.dart';

// ── Repository provider ────────────────────────────────────────────────────────

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoNutritionRepository(ref.watch(demoStoreProvider));
  }
  final apiClient = ref.read(apiClientProvider);
  return DioNutritionRepository(apiClient);
});

// ── Tổng quan tháng ───────────────────────────────────────────────────────────

/// Dữ liệu tổng quan của tháng chứa ngày truyền vào (key = ngày 1 của tháng,
/// xem [monthKey]). Màn Stats invalidate khi mở chế độ Tháng để luôn mới sau
/// khi thêm/sửa món ở chế độ Ngày.
final nutritionMonthProvider = FutureProvider.autoDispose
    .family<NutritionMonthData, DateTime>((ref, month) {
  return ref.watch(nutritionRepositoryProvider).getMonthData(month);
});

DateTime monthKey(DateTime d) => DateTime(d.year, d.month);

// ── State cho màn tracking dinh dưỡng ─────────────────────────────────────────

/// Trạng thái giao diện của tab Stats: ngày đang chọn + dữ liệu dinh dưỡng.
/// viewMode (Ngày/Tháng) được quản lý cục bộ trong widget; dữ liệu chế độ
/// Tháng nằm ở [nutritionMonthProvider].
class NutritionDayState {
  final DateTime selectedDate;
  final NutritionDayData dayData;

  /// true khi vừa đổi sang ngày chưa có trong cache: [dayData] vẫn là của ngày
  /// trước, UI nên làm mờ + khoá thao tác cho tới khi dữ liệu mới về.
  final bool isSwitching;

  const NutritionDayState({
    required this.selectedDate,
    required this.dayData,
    this.isSwitching = false,
  });

  NutritionDayState copyWith({
    DateTime? selectedDate,
    NutritionDayData? dayData,
    bool? isSwitching,
  }) {
    return NutritionDayState(
      selectedDate: selectedDate ?? this.selectedDate,
      dayData: dayData ?? this.dayData,
      isSwitching: isSwitching ?? this.isSwitching,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

@riverpod
class NutritionDayNotifier extends _$NutritionDayNotifier {
  /// Cache dữ liệu theo ngày — quay lại ngày đã xem thì hiện ngay, đồng thời
  /// tải lại ngầm để luôn đúng (stale-while-revalidate).
  final Map<DateTime, NutritionDayData> _cache = {};

  /// Tăng mỗi lần chọn ngày; response nào về sau lượt chọn mới hơn thì bỏ qua
  /// (bấm nhanh nhiều ngày không bị ngày cũ ghi đè ngày mới).
  int _selectSeq = 0;
  MealSaveOperation _addOperation = MealSaveOperation();

  static DateTime _key(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<NutritionDayData> _fetch(DateTime date) async {
    final sequence = _selectSeq;
    final data = await ref.read(nutritionRepositoryProvider).getDayData(date);
    if (sequence == _selectSeq) _cache[_key(date)] = data;
    return data;
  }

  @override
  Future<NutritionDayState> build() async {
    ref.watch(authNotifierProvider);
    ref.watch(nutritionRepositoryProvider);
    final today = ref.watch(currentDayProvider);
    state = const AsyncLoading();
    _cache.clear();
    _selectSeq++;
    _addOperation = MealSaveOperation();
    final dayData = await _fetch(today);
    _prefetchAround(today);
    return NutritionDayState(selectedDate: today, dayData: dayData);
  }

  /// Chọn ngày mới: header/chip đổi NGAY, dữ liệu lấy từ cache nếu có rồi
  /// tải lại ngầm. Không set AsyncLoading để tránh nhấp nháy cả màn.
  Future<void> selectDate(DateTime date) async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (_sameDay(current.selectedDate, date) && !current.isSwitching) return;

    final seq = ++_selectSeq;
    final cached = _cache[_key(date)];
    state = AsyncData(NutritionDayState(
      selectedDate: date,
      dayData: cached ?? current.dayData,
      isSwitching: cached == null,
    ));

    try {
      final dayData = await _fetch(date);
      if (seq != _selectSeq) return;
      state = AsyncData(NutritionDayState(selectedDate: date, dayData: dayData));
      _prefetchAround(date);
    } catch (_) {
      if (seq != _selectSeq) return;
      if (cached != null) return; // đang có dữ liệu cache → giữ nguyên
      // Không tải được → quay lại ngày trước để UI không kẹt ở trạng thái mờ.
      state = AsyncData(current.copyWith(isSwitching: false));
      rethrow;
    }
  }

  /// Tải trước ngày liền kề để vuốt/bấm sang là có dữ liệu ngay.
  void _prefetchAround(DateTime date) {
    for (final d in [
      date.subtract(const Duration(days: 1)),
      date.add(const Duration(days: 1)),
    ]) {
      if (_cache.containsKey(_key(d))) continue;
      _fetch(d).ignore();
    }
  }

  /// Tải lại ngày đang chọn — gọi sau mọi thay đổi (thêm/sửa/xoá món).
  Future<void> refreshSelectedDate() async {
    ref.invalidate(homeSummaryProvider);
    ref.invalidate(homeDayMapProvider);
    ref.invalidate(nutritionMonthProvider);
    final current = state.valueOrNull;
    final sequence = _selectSeq;
    final date = current?.selectedDate ?? DateTime.now();
    final dayData = await _fetch(date);
    if (sequence != _selectSeq) return;
    final latest = state.valueOrNull;
    if (latest != null && !_sameDay(latest.selectedDate, date)) return;
    state = AsyncData(NutritionDayState(selectedDate: date, dayData: dayData));
  }

  /// Thêm 1 món vào bữa [mealType] của ngày đang chọn, rồi refresh ngày đó.
  /// [eatenTime] chỉ nên truyền khi bữa chưa có giờ VÀ ngày đang chọn là hôm
  /// nay (theo "Luồng Flutter" trong contract) — quyết định này do caller làm.
  Future<void> addMealItem({
    required MealType mealType,
    String? eatenTime,
    required MealItemInput item,
  }) async {
    final current = state.valueOrNull;
    final date = current?.selectedDate ?? DateTime.now();
    final repo = ref.read(nutritionRepositoryProvider);
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    final operation = _addOperation;
    await operation.save(
      payload: {
        'session': generation,
        'date': date.toIso8601String(), 'mealType': mealType.apiValue,
        'eatenTime': eatenTime, 'item': item.toJson(),
      },
      write: (key) async {
        await repo.addMealItem(date: date, mealType: mealType,
            eatenTime: eatenTime, item: item, idempotencyKey: key);
      },
      refresh: () async {
        if (storage.isCurrentSession(generation)) await refreshSelectedDate();
      },
    );
    if (identical(operation, _addOperation) && operation.saved) {
      _addOperation = MealSaveOperation();
    }
  }

  Future<void> updateMealItem({
    required String mealId,
    required String itemId,
    required MealItemInput item,
  }) async {
    final repo = ref.read(nutritionRepositoryProvider);
    await repo.updateMealItem(mealId: mealId, itemId: itemId, item: item);
    refreshSelectedDate().ignore();
  }

  Future<void> deleteMealItem({
    required String mealId,
    required String itemId,
  }) async {
    final repo = ref.read(nutritionRepositoryProvider);
    await repo.deleteMealItem(mealId: mealId, itemId: itemId);
    refreshSelectedDate().ignore();
  }

  /// Refresh ngày [date] nếu đó đúng là ngày đang được xem — dùng sau khi
  /// một màn khác (vd kết quả phân tích AI) lưu dữ liệu cho ngày này, để
  /// tránh tải lại nhầm ngày đang hiển thị.
  Future<void> refreshIfSelected(DateTime date) async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (_sameDay(current.selectedDate, date)) {
      await refreshSelectedDate();
    } else {
      // Ngày khác vừa được ghi dữ liệu → bỏ cache để lần xem sau tải mới.
      _cache.remove(_key(date));
      ref.invalidate(homeSummaryProvider);
      ref.invalidate(homeDayMapProvider);
      ref.invalidate(nutritionMonthProvider);
    }
  }
}
