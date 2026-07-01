import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/daily_nutrition.dart';
import '../data/repositories/nutrition_repository.dart';

part 'nutrition_provider.g.dart';

// ── Repository provider ────────────────────────────────────────────────────────
// Để nối backend thật: thay `MockNutritionRepository()` bằng impl HTTP mới.
// Không cần sửa notifier hay widget.

final nutritionRepositoryProvider = Provider<NutritionRepository>(
  (_) => MockNutritionRepository(),
);

// ── State cho màn tracking dinh dưỡng ─────────────────────────────────────────

/// Trạng thái giao diện của tab Stats: ngày đang chọn + dữ liệu dinh dưỡng.
/// viewMode (Ngày/Tháng) được quản lý cục bộ trong widget vì không ảnh hưởng
/// đến việc tải dữ liệu (Tháng hiện là placeholder).
class NutritionDayState {
  final DateTime selectedDate;
  final NutritionDayData dayData;

  const NutritionDayState({
    required this.selectedDate,
    required this.dayData,
  });

  NutritionDayState copyWith({
    DateTime? selectedDate,
    NutritionDayData? dayData,
  }) {
    return NutritionDayState(
      selectedDate: selectedDate ?? this.selectedDate,
      dayData: dayData ?? this.dayData,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

@riverpod
class NutritionDayNotifier extends _$NutritionDayNotifier {
  @override
  Future<NutritionDayState> build() async {
    final repo = ref.read(nutritionRepositoryProvider);
    final today = DateTime.now();
    final dayData = await repo.getDayData(today);
    return NutritionDayState(selectedDate: today, dayData: dayData);
  }

  /// Chọn ngày mới và tải dữ liệu tương ứng.
  /// Không set AsyncLoading trước await để tránh nhấp nháy chip/header.
  Future<void> selectDate(DateTime date) async {
    final repo = ref.read(nutritionRepositoryProvider);
    final dayData = await repo.getDayData(date);
    state = AsyncData(
      NutritionDayState(selectedDate: date, dayData: dayData),
    );
  }
}
