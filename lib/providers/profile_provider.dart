import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/health_profile.dart';
import '../data/repositories/profile_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

part 'profile_provider.g.dart';

// ── Repository provider ───────────────────────────────────────────────────────

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoProfileRepository(ref.watch(demoStoreProvider));
  }
  final apiClient = ref.read(apiClientProvider);
  return DioProfileRepository(apiClient);
});

// ── Notifier ──────────────────────────────────────────────────────────────────
//
// Phụ thuộc authNotifierProvider: khi auth đổi (login/logout/đổi tài khoản)
// provider này rebuild và refetch. `state = AsyncLoading()` được set thủ công
// ngay đầu build() để xoá sạch dữ liệu cũ trước khi fetch mới — tránh
// Riverpod giữ lại `valueOrNull` của tài khoản trước trong lúc đang tải lại
// (hành vi "seamless refresh" mặc định của AsyncNotifier).
@riverpod
class ProfileNotifier extends _$ProfileNotifier {
  @override
  Future<HealthProfile?> build() async {
    // Xoá ngay dữ liệu cũ (nếu có) mỗi khi provider này được (re)build —
    // đảm bảo không bao giờ hiển thị hồ sơ của tài khoản trước.
    state = const AsyncLoading();

    final isAuth = await ref.watch(authNotifierProvider.future);
    if (!isAuth) return null;

    final repo = ref.read(profileRepositoryProvider);
    return repo.getProfile();
  }

  /// Lưu hồ sơ (PUT /profile) và cập nhật state với dữ liệu mới trả về.
  /// Ném [ApiException] để UI bắt và hiển thị lỗi.
  Future<HealthProfile> save(ProfileUpdateInput input) async {
    final repo = ref.read(profileRepositoryProvider);
    final updated = await repo.updateProfile(input);
    state = AsyncData(updated);
    return updated;
  }

  /// Tải lại hồ sơ hiện tại (vd sau khi cập nhật cân nặng qua tab Stats).
  Future<void> refresh() async {
    final repo = ref.read(profileRepositoryProvider);
    final updated = await repo.getProfile();
    state = AsyncData(updated);
  }
}
