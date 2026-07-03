import 'package:dio/dio.dart';
import '../api_client.dart';
import '../models/api_response.dart';
import '../models/token_response.dart';
import '../token_storage.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class AuthRepository {
  /// Returns true when a valid access token is stored locally.
  Future<bool> isAuthenticated();

  /// Registers a new account. Throws [ApiException] on failure.
  /// On success the backend sends an OTP to [email].
  ///
  /// [fullName], [dob] (format `yyyy-MM-dd`) and [gender]
  /// (`MALE`|`FEMALE`|`OTHER`) are optional at the backend level, but this
  /// client only omits them from the request body when null.
  Future<void> register(
    String email,
    String password, {
    String? fullName,
    String? dob,
    String? gender,
  });

  /// Verifies the OTP code sent to [email]. Throws [ApiException] on failure.
  Future<void> verifyOtp(String email, String otp);

  /// Resends an OTP to [email]. Throws [ApiException] on failure.
  Future<void> resendOtp(String email);

  /// Authenticates the user, persists tokens. Throws [ApiException] on failure.
  Future<void> login(String email, String password);

  /// Gửi yêu cầu quên mật khẩu — backend luôn trả 200 (anti-enumeration).
  /// OTP sẽ được gửi qua email nếu tài khoản tồn tại và đang hoạt động.
  Future<void> forgotPassword(String email);

  /// Đặt lại mật khẩu bằng mã OTP đã nhận qua email. Ném [ApiException] nếu thất bại.
  Future<void> resetPassword(String email, String otp, String newPassword);

  /// Calls the logout endpoint (best-effort) then clears all stored tokens.
  Future<void> logout();
}

// ── Dio-backed implementation ─────────────────────────────────────────────────

class DioAuthRepository implements AuthRepository {
  DioAuthRepository(this._apiClient, this._tokenStorage);

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Dio get _dio => _apiClient.dio;

  // ── isAuthenticated ──────────────────────────────────────────────────────────

  @override
  Future<bool> isAuthenticated() => _tokenStorage.hasToken();

  // ── register ─────────────────────────────────────────────────────────────────

  @override
  Future<void> register(
    String email,
    String password, {
    String? fullName,
    String? dob,
    String? gender,
  }) async {
    try {
      final data = <String, dynamic>{'email': email, 'password': password};
      if (fullName != null) data['fullName'] = fullName;
      if (dob != null) data['dob'] = dob;
      if (gender != null) data['gender'] = gender;

      await _dio.post('/auth/register', data: data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── verifyOtp ────────────────────────────────────────────────────────────────

  @override
  Future<void> verifyOtp(String email, String otp) async {
    try {
      await _dio.post(
        '/auth/verify-otp',
        data: {'email': email, 'otp': otp},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── resendOtp ────────────────────────────────────────────────────────────────

  @override
  Future<void> resendOtp(String email) async {
    try {
      await _dio.post(
        '/auth/resend-otp',
        data: {'email': email},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── login ────────────────────────────────────────────────────────────────────

  @override
  Future<void> login(String email, String password) async {
    try {
      final resp = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      final data = resp.data as Map<String, dynamic>;
      final tokenResponse = TokenResponse.fromJson(
        data['result'] as Map<String, dynamic>,
      );
      await _tokenStorage.saveTokens(
        accessToken: tokenResponse.accessToken,
        refreshToken: tokenResponse.refreshToken,
      );
      await _tokenStorage.saveEmail(email);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── forgotPassword ───────────────────────────────────────────────────────────

  @override
  Future<void> forgotPassword(String email) async {
    try {
      await _dio.post(
        '/auth/forgot-password',
        data: {'email': email},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── resetPassword ─────────────────────────────────────────────────────────────

  @override
  Future<void> resetPassword(
    String email,
    String otp,
    String newPassword,
  ) async {
    try {
      await _dio.post(
        '/auth/reset-password',
        data: {'email': email, 'otp': otp, 'newPassword': newPassword},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── logout ───────────────────────────────────────────────────────────────────

  @override
  Future<void> logout() async {
    final accessToken = await _tokenStorage.readAccessToken();
    final refreshToken = await _tokenStorage.readRefreshToken();

    // Best-effort: don't fail logout if the network call fails.
    if (refreshToken != null) {
      try {
        await _dio.post(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
          options: Options(
            headers: accessToken != null
                ? {'Authorization': 'Bearer $accessToken'}
                : null,
          ),
        );
      } catch (_) {
        // Ignore errors — we always clear local tokens.
      }
    }

    await _tokenStorage.clear();
  }
}
