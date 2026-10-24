import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import '../utils/maintenance_helpers.dart';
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
  ApiClient({
    String? baseUrl,
    TokenStorage? tokenStorage,
    HttpClientAdapter? httpClientAdapter,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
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
    // httpClientAdapter chỉ để test (mock adapter); production dùng mặc định.
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }
    _dio.interceptors.add(
      AuthInterceptor(
        _dio,
        _tokenStorage,
        _emitForceLogout,
        onMaintenance: _emitMaintenance,
        refreshAdapter: httpClientAdapter,
      ),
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

  // Server trả 503 {code: "maintenance"} → phát sự kiện (throttle ~10 s) để
  // AppStatusNotifier refetch /app/status và router chuyển sang màn bảo trì
  // ngay, thay vì chỉ hiện toast lỗi cho từng request.
  final StreamController<void> _maintenanceController =
      StreamController<void>.broadcast();
  final EventThrottle _maintenanceThrottle =
      EventThrottle(const Duration(seconds: 10));

  /// Emits (throttled to once per ~10 s) when any response is HTTP 503 with
  /// code "maintenance". Listened to by [AppStatusNotifier].
  Stream<void> get onMaintenance => _maintenanceController.stream;

  void _emitMaintenance() {
    if (_maintenanceController.isClosed) return;
    if (!_maintenanceThrottle.tryAcquire()) return;
    _maintenanceController.add(null);
  }

  /// Exposed for repository implementations.
  Dio get dio => _dio;

  /// Call when the owning scope is disposed (app-lifetime singleton in
  /// practice, but kept for completeness/testability).
  void dispose() {
    _forceLogoutController.close();
    _maintenanceController.close();
  }
}

// ── Refresh classification ─────────────────────────────────────────────────────
// Mirror Frontend-Webapp callRefresh ("ok" | "invalid" | "network"): chỉ khi
// refresh token thực sự bị từ chối mới đăng xuất; mất mạng / timeout / 5xx
// (kể cả 503 bảo trì) giữ nguyên token.

enum RefreshOutcome { ok, invalid, network }

/// True nếu [err] là HTTP 503 với code "maintenance".
bool isMaintenanceError(DioException err) {
  final resp = err.response;
  if (resp?.statusCode != 503) return false;
  final data = resp!.data;
  return data is Map && data['code'] == 'maintenance';
}

/// Phân loại lỗi của request /auth/refresh.
@visibleForTesting
RefreshOutcome classifyRefreshError(DioException e) {
  final status = e.response?.statusCode;
  if (status == 400 || status == 401 || status == 403) {
    return RefreshOutcome.invalid;
  }
  // Không có response (mất mạng, timeout), >= 500, hoặc 4xx khác (408/429…)
  // → không có bằng chứng token hỏng, giữ phiên.
  return RefreshOutcome.network;
}

/// Phân loại body 2xx của /auth/refresh; lưu token qua [save] khi hợp lệ.
@visibleForTesting
Future<RefreshOutcome> classifyRefreshSuccess(
  dynamic body,
  Future<void> Function(String access, String refresh) save,
) async {
  // Body không phải JSON object → coi là lỗi tạm (như web: parse lỗi).
  if (body is! Map) return RefreshOutcome.network;
  final result = body['result'];
  if (body['code'] == 'success' &&
      result is Map &&
      result['accessToken'] is String &&
      result['refreshToken'] is String) {
    await save(
      result['accessToken'] as String,
      result['refreshToken'] as String,
    );
    return RefreshOutcome.ok;
  }
  return RefreshOutcome.invalid;
}

// ── Auth interceptor ──────────────────────────────────────────────────────────
// 1. Attaches "Authorization: Bearer <accessToken>" for non-public endpoints.
// 2. On 401 from a non-public endpoint, attempts a single token refresh.
//    - ok      → retry the original request.
//    - invalid → clear tokens, force-logout, reject with the original error.
//    - network → keep tokens, reject with the original error.
// 3. On 503 {code: "maintenance"} → notify via onMaintenance callback.

class AuthInterceptor extends Interceptor {
  AuthInterceptor(
    this._dio,
    this._storage,
    this._onRefreshFailed, {
    void Function()? onMaintenance,
    HttpClientAdapter? refreshAdapter,
  })  : _onMaintenance = onMaintenance,
        _refreshAdapter = refreshAdapter;

  final Dio _dio;
  final TokenStorage _storage;
  final void Function() _onRefreshFailed;
  final void Function()? _onMaintenance;
  final HttpClientAdapter? _refreshAdapter;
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

    // 503 bảo trì → báo để app refetch status và chuyển màn ngay. Request vẫn
    // bị reject như cũ; không xoá state/draft nào ở tầng này.
    if (isMaintenanceError(err)) _onMaintenance?.call();

    // Only attempt refresh for HTTP 401 on non-public, non-refresh endpoints.
    // Checking _isPublicPath here prevents an infinite loop on /auth/refresh 401.
    if (statusCode == 401 && !_isPublicPath(path) && !_isRefreshing) {
      _isRefreshing = true;
      RefreshOutcome outcome;
      try {
        outcome = await _attemptRefresh();
      } catch (_) {
        // Lỗi bất ngờ (vd storage) — không phải bằng chứng token hỏng.
        outcome = RefreshOutcome.network;
      } finally {
        _isRefreshing = false;
      }

      switch (outcome) {
        case RefreshOutcome.ok:
          // Retry the original request with the new access token. Lỗi của
          // chính request retry được trả nguyên, KHÔNG đăng xuất.
          try {
            final accessToken = await _storage.readAccessToken();
            final retryOptions = err.requestOptions;
            retryOptions.headers['Authorization'] = 'Bearer $accessToken';
            final response = await _dio.fetch(retryOptions);
            handler.resolve(response);
          } on DioException catch (retryErr) {
            handler.next(retryErr);
          } catch (_) {
            handler.next(err);
          }
          return;
        case RefreshOutcome.invalid:
          // Refresh token bị từ chối: clear tokens and notify listeners
          // (AuthNotifier) so the app-wide auth state — and go_router's
          // redirect — reflect the logout immediately.
          await _storage.clear();
          _onRefreshFailed();
        case RefreshOutcome.network:
          // Mất mạng / timeout / 5xx: giữ token, user vẫn đăng nhập và có thể
          // thử lại. Reject với lỗi gốc.
          break;
      }
    }

    handler.next(err);
  }

  Future<RefreshOutcome> _attemptRefresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return RefreshOutcome.invalid;
    }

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
    if (_refreshAdapter != null) bare.httpClientAdapter = _refreshAdapter;

    try {
      final resp = await bare.post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      return await classifyRefreshSuccess(
        resp.data,
        (a, r) => _storage.saveTokens(accessToken: a, refreshToken: r),
      );
    } on DioException catch (e) {
      if (isMaintenanceError(e)) _onMaintenance?.call();
      return classifyRefreshError(e);
    } catch (_) {
      return RefreshOutcome.network;
    }
  }
}
