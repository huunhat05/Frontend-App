import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/demo/demo_repositories.dart';
import '../data/models/app_status.dart';
import '../data/repositories/app_status_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

part 'app_status_provider.g.dart';

// ── Repository provider ───────────────────────────────────────────────────────

final appStatusRepositoryProvider = Provider<AppStatusRepository>((ref) {
  if (ref.watch(demoSessionProvider)) return const DemoAppStatusRepository();
  final apiClient = ref.read(apiClientProvider);
  return DioAppStatusRepository(apiClient);
});

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Fetches app status (maintenance, update, announcement) from the backend.
///
/// Called once at startup and again whenever the app resumes from background.
/// Network failures resolve to [AppStatus.benign] so the app remains usable
/// even when the status endpoint is unreachable.
@riverpod
class AppStatusNotifier extends _$AppStatusNotifier {
  @override
  Future<AppStatus> build() async {
    final repo = ref.read(appStatusRepositoryProvider);

    // Giá trị trước đó (khi refetch) — để không "thả" user khỏi màn bảo trì
    // chỉ vì lần kiểm tra lại gặp lỗi mạng.
    AppStatus? previous;
    try {
      previous = state.valueOrNull;
    } catch (_) {
      previous = null;
    }

    // Bridge: ApiClient phát sự kiện (đã throttle) khi gặp 503 "maintenance" →
    // refetch ngay để router chuyển sang màn bảo trì. Dùng thẳng provider
    // apiClient (không import ngược api_client ← providers).
    final apiClient = ref.read(apiClientProvider);
    final sub = apiClient.onMaintenance.listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);

    try {
      final info = await PackageInfo.fromPlatform();
      return await repo.fetchStatus(currentVersion: info.version);
    } catch (_) {
      // Lỗi mạng/parse: đang bảo trì thì giữ nguyên trạng thái bảo trì (đợi
      // lần kiểm tra sau); ngược lại trả benign để app vẫn dùng được.
      if (previous != null && previous.maintenance.active) return previous;
      return AppStatus.benign();
    }
  }
}
