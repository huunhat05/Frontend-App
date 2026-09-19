import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/api_client.dart';
import '../data/token_storage.dart';
import '../data/repositories/auth_repository.dart';

part 'auth_provider.g.dart';

// ── Infrastructure providers ───────────────────────────────────────────────────

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => TokenStorage(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.read(tokenStorageProvider);
  return ApiClient(tokenStorage: tokenStorage);
});

// ── Repository provider ───────────────────────────────────────────────────────
// Trỏ sang DioAuthRepository (real backend).  Thay giá trị này để mock khi test.

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.read(apiClientProvider);
  final tokenStorage = ref.read(tokenStorageProvider);
  return DioAuthRepository(apiClient, tokenStorage);
});

// Email của user đang đăng nhập (lấy từ secure storage, lưu lúc login).
// watch authNotifierProvider để tự đọc lại khi đăng nhập/đăng xuất.
final currentUserEmailProvider = FutureProvider<String?>((ref) async {
  ref.watch(authNotifierProvider);
  final tokenStorage = ref.read(tokenStorageProvider);
  return tokenStorage.readUserEmail();
});

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Auth state: true = đã đăng nhập, false = chưa đăng nhập.
/// AsyncLoading khi đang khởi tạo.
@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  Future<bool> build() async {
    final repo = ref.read(authRepositoryProvider);
    final apiClient = ref.read(apiClientProvider);

    // Bridge: khi ApiClient/interceptor xác định refresh token thất bại
    // (401 → refresh fail), nó phát sự kiện forceLogout. Lắng nghe ở đây để
    // đồng bộ auth state — mà go_router redirect dựa vào — thay vì để state
    // treo ở AsyncData(true) trong khi token đã bị xoá.
    final subscription = apiClient.onForceLogout.listen((_) {
      state = const AsyncData(false);
    });
    ref.onDispose(subscription.cancel);

    return repo.isAuthenticated();
  }

  // ── register ────────────────────────────────────────────────────────────────
  // Không thay đổi state — sau register user cần verify OTP trước khi login.
  // Ném ApiException để screen bắt và hiển thị lỗi.

  Future<void> register(
    String email,
    String password, {
    String? fullName,
    String? dob,
    String? gender,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.register(
      email,
      password,
      fullName: fullName,
      dob: dob,
      gender: gender,
    );
  }

  // ── verifyOtp ────────────────────────────────────────────────────────────────

  Future<void> verifyOtp(String email, String otp) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.verifyOtp(email, otp);
  }

  // ── resendOtp ────────────────────────────────────────────────────────────────

  Future<void> resendOtp(String email) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.resendOtp(email);
  }

  // ── forgotPassword ───────────────────────────────────────────────────────────
  // Không thay đổi auth state — chỉ kích hoạt gửi OTP qua backend.
  // Ném ApiException để screen bắt và hiển thị lỗi.

  Future<void> forgotPassword(String email) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.forgotPassword(email);
  }

  // ── resetPassword ─────────────────────────────────────────────────────────────
  // Không thay đổi auth state — user vẫn cần đăng nhập sau khi đặt lại mật khẩu.
  // Ném ApiException để screen bắt và hiển thị lỗi.

  Future<void> resetPassword(
    String email,
    String otp,
    String newPassword,
  ) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.resetPassword(email, otp, newPassword);
  }

  // ── changePassword ───────────────────────────────────────────────────────────
  // Backend thu hồi mọi phiên đăng nhập ngay khi đổi mật khẩu thành công → tự
  // logout cục bộ ở đây (xoá token, đổi state sang false) để đồng bộ ngay thay
  // vì chờ request kế tiếp bị 401 rồi mới phát hiện. go_router redirect (dựa
  // trên state này) sẽ tự đưa người dùng về màn đăng nhập.

  Future<void> changePassword(String currentPassword, String newPassword) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.changePassword(currentPassword, newPassword);
    await repo.logout();
    state = const AsyncData(false);
  }

  // ── login ────────────────────────────────────────────────────────────────────
  // Lưu token qua repo, sau đó đổi state sang true để router redirect về home.

  Future<void> login(String email, String password) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.login(email, password);
    state = const AsyncData(true);
  }

  // ── loginWithGoogle ──────────────────────────────────────────────────────────
  // Giống login: repo lưu token, đổi state sang true để router redirect về home.
  // Ném ApiException để screen bắt (code google_sign_in_canceled = user huỷ).

  Future<void> loginWithGoogle() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.loginWithGoogle();
    state = const AsyncData(true);
  }

  // ── logout ───────────────────────────────────────────────────────────────────

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logout();
    state = const AsyncData(false);
  }
}
