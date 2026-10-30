import 'package:dio/dio.dart';
import 'package:google_sign_in/google_sign_in.dart';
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

  /// Đăng nhập bằng Google: mở account chooser, lấy idToken rồi đổi lấy token
  /// của backend qua `/auth/google`. Ném [ApiException] nếu thất bại; nếu user
  /// huỷ chọn tài khoản thì code là [AuthRepository.googleCanceledCode].
  Future<void> loginWithGoogle();

  /// ApiException.code khi user tự huỷ Google Sign-In — UI nên bỏ qua im lặng.
  static const googleCanceledCode = 'google_sign_in_canceled';

  /// Gửi yêu cầu quên mật khẩu — backend luôn trả 200 (anti-enumeration).
  /// OTP sẽ được gửi qua email nếu tài khoản tồn tại và đang hoạt động.
  Future<void> forgotPassword(String email);

  /// Đặt lại mật khẩu bằng mã OTP đã nhận qua email. Ném [ApiException] nếu thất bại.
  Future<void> resetPassword(String email, String otp, String newPassword);

  /// Đổi mật khẩu khi đã đăng nhập (yêu cầu mật khẩu hiện tại đúng). Ném
  /// [ApiException] nếu thất bại (vd sai mật khẩu hiện tại, mật khẩu mới không
  /// hợp lệ). Backend thu hồi TOÀN BỘ phiên đăng nhập sau khi đổi thành công —
  /// caller (AuthNotifier) chịu trách nhiệm tự logout cục bộ để đồng bộ.
  Future<void> changePassword(String currentPassword, String newPassword);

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
    final clearing = _tokenStorage.clear();
    final generation = _tokenStorage.sessionGeneration;
    await clearing;
    try {
      final resp = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      final data = resp.data as Map<String, dynamic>;
      final tokenResponse = TokenResponse.fromJson(
        data['result'] as Map<String, dynamic>,
      );
      final saved = await _tokenStorage.saveTokensForSession(
        expectedGeneration: generation,
        accessToken: tokenResponse.accessToken,
        refreshToken: tokenResponse.refreshToken, email: email);
      if (!saved) throw const ApiException(code: 'session_changed', message: 'Session changed.');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── loginWithGoogle ──────────────────────────────────────────────────────────

  // GoogleSignIn.instance.initialize() chỉ được gọi đúng một lần mỗi process.
  // Lưu Future để các lần gọi sau (login/logout) dùng lại; reset nếu lỗi.
  static Future<void>? _googleInit;

  Future<void> _ensureGoogleInitialized() async {
    try {
      final id = kGoogleServerClientId.isEmpty ? null : kGoogleServerClientId;
      await (_googleInit ??= GoogleSignIn.instance.initialize(
        serverClientId: id,
      ));
    } catch (_) {
      _googleInit = null;
      rethrow;
    }
  }

  @override
  Future<void> loginWithGoogle() async {
    final clearing = _tokenStorage.clear();
    final generation = _tokenStorage.sessionGeneration;
    await clearing;
    if (kGoogleServerClientId.isEmpty) {
      throw const ApiException(
        code: 'google_not_configured',
        message: 'Đăng nhập Google chưa được cấu hình '
            '(thiếu GOOGLE_SERVER_CLIENT_ID).',
      );
    }

    final GoogleSignInAccount account;
    try {
      await _ensureGoogleInitialized();
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const ApiException(
          code: AuthRepository.googleCanceledCode,
          message: 'Đã huỷ đăng nhập Google.',
        );
      }
      throw ApiException(
        code: 'google_sign_in_failed',
        message: 'Đăng nhập Google thất bại, vui lòng thử lại.'
            '${e.description != null ? '\n(${e.description})' : ''}',
      );
    }

    await _loginWithGoogleAccount(account, generation);
  }

  Future<void> _loginWithGoogleAccount(GoogleSignInAccount account, int generation) async {
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const ApiException(
        code: 'google_sign_in_failed',
        message: 'Không lấy được Google ID token, vui lòng thử lại.',
      );
    }

    try {
      final resp = await _dio.post(
        '/auth/google',
        data: {'idToken': idToken},
      );
      final data = resp.data as Map<String, dynamic>;
      final tokenResponse = TokenResponse.fromJson(
        data['result'] as Map<String, dynamic>,
      );
      final saved = await _tokenStorage.saveTokensForSession(
        expectedGeneration: generation,
        accessToken: tokenResponse.accessToken,
        refreshToken: tokenResponse.refreshToken, email: account.email);
      if (!saved) throw const ApiException(code: 'session_changed', message: 'Session changed.');
    } on DioException catch (e) {
      // Backend từ chối → sign out Google để lần sau account chooser hiện lại.
      await _signOutGoogle(generation);
      throw ApiException.fromDioException(e);
    }
  }

  /// Best-effort: không bao giờ ném lỗi.
  Future<void> _signOutGoogle([int? generation]) async {
    try {
      await _ensureGoogleInitialized();
      if (generation != null && !_tokenStorage.isCurrentSession(generation)) return;
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore — sign out Google không được chặn luồng chính.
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

  // ── changePassword ───────────────────────────────────────────────────────────

  @override
  Future<void> changePassword(String currentPassword, String newPassword) async {
    try {
      await _dio.post(
        '/auth/change-password',
        data: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  // ── logout ───────────────────────────────────────────────────────────────────

  @override
  Future<void> logout() async {
    final clearing = _tokenStorage.snapshotAndClear();
    final generation = _tokenStorage.sessionGeneration;
    final snapshot = await clearing;
    final accessToken = snapshot.accessToken;
    final refreshToken = snapshot.refreshToken;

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

    // Sign out Google (nếu có) để lần đăng nhập sau hiện account chooser.
    if (_tokenStorage.isCurrentSession(generation)) await _signOutGoogle(generation);
  }
}
