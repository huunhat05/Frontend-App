import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/api_client.dart';
import '../data/pending_checkout_store.dart';
import '../data/demo/demo_store.dart';
import '../data/models/api_response.dart';
import '../data/token_storage.dart';
import '../data/repositories/auth_repository.dart';
import '../utils/review_prompt.dart';
import 'analysis_job_provider.dart';
import 'coach_provider.dart';
import 'demo_provider.dart';

part 'auth_provider.g.dart';

// ── Infrastructure providers ───────────────────────────────────────────────────

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => TokenStorage(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.read(tokenStorageProvider);
  final client = ApiClient(tokenStorage: tokenStorage);
  ref.onDispose(client.dispose);
  return client;
});

// ── Repository provider ───────────────────────────────────────────────────────
// Trỏ sang DioAuthRepository (real backend).  Thay giá trị này để mock khi test.
// Tài khoản demo không đi qua repository này — AuthNotifier tự xử lý.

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
  int _authOperation = 0;
  @override
  Future<bool> build() async {
    final repo = ref.read(authRepositoryProvider);
    final apiClient = ref.read(apiClientProvider);
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    final operation = _authOperation;
    var disposed = false;
    ref.onDispose(() { disposed = true; _authOperation++; });

    // Bridge: khi ApiClient/interceptor xác định refresh token thất bại
    // (401 → refresh fail), nó phát sự kiện forceLogout. Lắng nghe ở đây để
    // đồng bộ auth state — mà go_router redirect dựa vào — thay vì để state
    // treo ở AsyncData(true) trong khi token đã bị xoá.
    final subscription = apiClient.onForceLogout.listen((_) {
      _authOperation++;
      unawaited(PendingCheckoutStore.clear().catchError((Object _) {}));
      resetReviewPrompt();
      _clearAiSessionState();
      state = const AsyncData(false);
    });
    ref.onDispose(subscription.cancel);

    // Khôi phục phiên demo (nếu token đang lưu là token demo) trước khi báo
    // đã đăng nhập, để các repository provider chọn đúng Demo* ngay từ đầu.
    final isDemo = await storage.isDemoSession();
    if (disposed) return false;
    if (operation != _authOperation || !storage.isCurrentSession(generation)) {
      return state.valueOrNull ?? false;
    }
    ref.read(demoSessionProvider.notifier).set(isDemo);
    final authenticated = await repo.isAuthenticated();
    if (disposed) return false;
    if (operation != _authOperation || !storage.isCurrentSession(generation)) {
      return state.valueOrNull ?? false;
    }
    return authenticated;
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

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    if (ref.read(demoSessionProvider)) {
      throw const ApiException(
        code: 'demo_mode',
        message: 'Tài khoản demo không đổi được mật khẩu.',
      );
    }
    final repo = ref.read(authRepositoryProvider);
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    await repo.changePassword(currentPassword, newPassword);
    if (!storage.isCurrentSession(generation)) return;
    await logout();
  }

  // ── login ────────────────────────────────────────────────────────────────────
  // Lưu token qua repo, sau đó đổi state sang true để router redirect về home.

  Future<void> login(String email, String password) async {
    final operation = ++_authOperation;
    await PendingCheckoutStore.clear();
    if (operation != _authOperation) return;
    if (isDemoCredentials(email, password)) {
      final storage = ref.read(tokenStorageProvider);
      final saving = storage.saveDemoSession(kDemoEmail);
      final generation = storage.sessionGeneration;
      await saving;
      if (operation != _authOperation || !storage.isCurrentSession(generation)) return;
      ref.read(demoSessionProvider.notifier).set(true);
      state = const AsyncData(true);
      return;
    }
    final repo = ref.read(authRepositoryProvider);
    await repo.login(email, password);
    if (operation != _authOperation) return;
    ref.read(demoSessionProvider.notifier).set(false);
    state = const AsyncData(true);
  }

  // ── loginWithGoogle ──────────────────────────────────────────────────────────
  // Giống login: repo lưu token, đổi state sang true để router redirect về home.
  // Ném ApiException để screen bắt (code google_sign_in_canceled = user huỷ).

  Future<void> loginWithGoogle() async {
    final operation = ++_authOperation;
    await PendingCheckoutStore.clear();
    if (operation != _authOperation) return;
    final repo = ref.read(authRepositoryProvider);
    await repo.loginWithGoogle();
    if (operation != _authOperation) return;
    ref.read(demoSessionProvider.notifier).set(false);
    state = const AsyncData(true);
  }

  // ── dọn state AI khi rời phiên ──────────────────────────────────────────────
  // Job phân tích ảnh nền + lịch sử chat AI Coach là dữ liệu của tài khoản cũ:
  // bỏ đi để tài khoản đăng nhập sau không thấy pill/tin nhắn của người trước.

  void _clearAiSessionState() {
    ref.read(analysisJobProvider.notifier).clear();
    ref.invalidate(coachChatNotifierProvider);
  }

  // ── logout ───────────────────────────────────────────────────────────────────

  Future<void> logout() async {
    final operation = ++_authOperation;
    unawaited(PendingCheckoutStore.clear().catchError((Object _) {}));
    try {
      if (ref.read(demoSessionProvider)) {
        await ref.read(tokenStorageProvider).clear();
        if (operation != _authOperation) return;
        ref.read(demoSessionProvider.notifier).set(false);
        ref.invalidate(demoStoreProvider);
      } else {
        await ref.read(authRepositoryProvider).logout();
      }
    } catch (_) {
      if (operation != _authOperation) return;
      ref.read(demoSessionProvider.notifier).set(false);
      try { await ref.read(tokenStorageProvider).clear(); } catch (_) {}
    } finally {
      if (operation == _authOperation) {
        resetReviewPrompt();
        _clearAiSessionState();
        state = const AsyncData(false);
      }
    }
  }
}
