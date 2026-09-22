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
    try {
      final info = await PackageInfo.fromPlatform();
      return await repo.fetchStatus(currentVersion: info.version);
    } catch (_) {
      // Any network or parse error — return a benign all-false status so the
      // app stays fully usable.
      return AppStatus.benign();
    }
  }
}
