import 'dart:async';

import 'package:dio/dio.dart';
import 'token_storage.dart';

// ── Base URL ───────────────────────────────────────────────────────────────────
// Override at build time:
//   flutter run --dart-define=SNAF_API_BASE_URL=https://your-server/api/v1
const String kApiBaseUrl = String.fromEnvironment(
  'SNAF_API_BASE_URL',
  defaultValue: 'https://snaf.xemtruyen.live/api/v1',
);

// ── Google Sign-In ─────────────────────────────────────────────────────────────
// Client ID của OAuth client loại "Web" (không phải Android) — cần để Google
// trả về idToken cho backend verify. Client ID là public, override khi build:
//   flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com
const String kGoogleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue:
      '692409467167-44553lqf629u02pfddgi1ts1htr6udr9.apps.googleusercontent.com',
);

// ── Public auth endpoints — excluded from auth-header injection & 401-refresh ──
const _kPublicPaths = {
  '/auth/login',
  '/auth/google',
  '/auth/register',
  '/auth/verify-otp',
  '/auth/resend-otp',
  '/auth/refresh',
  '/auth/forgot-password',
  '/auth/reset-password',
};

bool _isPublicPath(String path) {
  // path is the request path relative to baseUrl, e.g. '/auth/login'
  return _kPublicPaths.any((p) => path.endsWith(p));
}

// ── ApiClient ─────────────────────────────────────────────────────────────────

class ApiClient {
  ApiClient({String? baseUrl, TokenStorage? tokenStorage})
      : _tokenStorage = tokenStorage ?? TokenStorage(),
        _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? kApiBaseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {
    _dio.interceptors.add(
      _AuthInterceptor(_dio, _tokenStorage, _emitForceLogout),
    );
  }

  final Dio _dio;
  final TokenStorage _tokenStorage;

  // Broadcast so that late/no listeners never throw; a force-logout event
  // that fires while nothing is subscribed is safely dropped — by the time a
  // 401-refresh-fail can happen the user is authenticated and AuthNotifier
  // (which subscribes in build()) is already alive.
  final StreamController<void> _forceLogoutController =
      StreamController<void>.broadcast();

  /// Emits an event whenever a token refresh fails (e.g. expired/invalid
  /// refresh token), i.e. the user has been force-logged-out at the HTTP
  /// layer. Listened to by [AuthNotifier] to sync app auth state.
  Stream<void> get onForceLogout => _forceLogoutController.stream;

  void _emitForceLogout() {
    if (!_forceLogoutController.isClosed) {
      _forceLogoutController.add(null);
    }
  }

  /// Exposed for repository implementations.
  Dio get dio => _dio;

  /// Call when the owning scope is disposed (app-lifetime singleton in
  /// practice, but kept for completeness/testability).
  void dispose() {
    _forceLogoutController.close();
  }
}

// ── Auth interceptor ──────────────────────────────────────────────────────────
// 1. Attaches "Authorization: Bearer <accessToken>" for non-public endpoints.
// 2. On 401 from a non-public endpoint, attempts a single token refresh.
//    If refresh succeeds → retry the original request.
//    If refresh fails → clear tokens and reject with the original error.

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._dio, this._storage, this._onRefreshFailed);

  final Dio _dio;
  final TokenStorage _storage;
  final void Function() _onRefreshFailed;
  bool _isRefreshing = false;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Luôn gọi handler: nếu interceptor async ném lỗi mà không gọi handler thì
    // request của Dio treo vĩnh viễn (timeout không áp dụng).
    try {
      if (!_isPublicPath(options.path)) {
        final token = await _storage.readAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
      }
    } catch (_) {
      // Không đọc được token → gửi không kèm Authorization (server trả 401).
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final path = err.requestOptions.path;

    // Only attempt refresh for HTTP 401 on non-public, non-refresh endpoints.
    // Checking _isPublicPath here prevents an infinite loop on /auth/refresh 401.
    if (statusCode == 401 && !_isPublicPath(path) && !_isRefreshing) {
      _isRefreshing = true;
      try {
        final refreshed = await _attemptRefresh();
        if (refreshed) {
          // Retry the original request with the new access token.
          final accessToken = await _storage.readAccessToken();
          final retryOptions = err.requestOptions;
          retryOptions.headers['Authorization'] = 'Bearer $accessToken';
          final response = await _dio.fetch(retryOptions);
          handler.resolve(response);
          return;
        }
      } catch (_) {
        // Refresh itself threw — fall through to reject.
      } finally {
        _isRefreshing = false;
      }

      // Refresh failed: clear tokens and notify listeners (AuthNotifier) so
      // the app-wide auth state — and go_router's redirect — reflect the
      // logout immediately instead of leaving stale AsyncData(true) around.
      await _storage.clear();
      _onRefreshFailed();
    }

    handler.next(err);
  }

  /// Returns true if the refresh succeeded and new tokens were saved.
  Future<bool> _attemptRefresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;

    // Use a bare Dio (no interceptors) to avoid interceptor re-entry.
    final bare = Dio(
      BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: _dio.options.connectTimeout,
        receiveTimeout: _dio.options.receiveTimeout,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    try {
      final resp = await bare.post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = resp.data as Map<String, dynamic>;
      if (data['code'] == 'success' && data['result'] is Map) {
        final result = data['result'] as Map<String, dynamic>;
        await _storage.saveTokens(
          accessToken: result['accessToken'] as String,
          refreshToken: result['refreshToken'] as String,
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
