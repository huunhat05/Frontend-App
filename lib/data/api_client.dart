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
  '/auth/logout',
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
      StreamController<void>.broadcast(sync: true);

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
      StreamController<void>.broadcast(sync: true);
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
    _dio.close(force: true);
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
// 2. On 401 from a non-public endpoint, attempts a single token refresh
//    (concurrent 401s of the same session share one refresh call).
//    - ok      → retry the original request once.
//    - invalid → clear tokens, force-logout, reject with the original error.
//    - network → keep tokens, reject with the original error.
// 3. On 503 {code: "maintenance"} → notify via onMaintenance callback.
// 4. Mỗi request gắn session generation lúc gửi. Phiên đổi (đăng xuất / đăng
//    nhập tài khoản khác) trong lúc request đang bay → bỏ response đó, không
//    refresh, không retry — dữ liệu của phiên cũ không lọt sang phiên mới.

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

  /// `options.extra` key: session generation lúc request được gửi lần đầu.
  static const _sessionKey = 'snaf.sessionGeneration';

  /// `options.extra` key: request này đã được retry sau refresh (chỉ retry 1 lần).
  static const _retryKey = 'snaf.authRetried';

  /// Refresh đang chạy — các 401 cùng phiên chờ chung future này.
  Future<RefreshOutcome>? _refreshFuture;
  int? _refreshGeneration;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isPublicPath(options.path)) {
      handler.next(options);
      return;
    }
    // Retry giữ generation của lần gửi đầu.
    final generation =
        options.extra[_sessionKey] as int? ?? _storage.sessionGeneration;
    options.extra[_sessionKey] = generation;

    // Luôn gọi handler: interceptor async ném lỗi mà không gọi handler thì
    // request của Dio treo vĩnh viễn (timeout không áp dụng).
    try {
      final token = await _storage.readAccessToken();
      if (!_storage.isCurrentSession(generation)) {
        handler.reject(_stale(options));
        return;
      }
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      } else {
        options.headers.remove('Authorization');
      }
      handler.next(options);
    } catch (error) {
      handler.reject(DioException(requestOptions: options, error: error));
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final generation = response.requestOptions.extra[_sessionKey] as int?;
    if (generation != null && !_storage.isCurrentSession(generation)) {
      handler.reject(_stale(response.requestOptions));
      return;
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // 503 bảo trì → báo để app refetch status và chuyển màn ngay. Request vẫn
    // bị reject như cũ.
    if (isMaintenanceError(err)) _onMaintenance?.call();

    final request = err.requestOptions;
    final generation = request.extra[_sessionKey] as int?;
    final shouldRefresh = err.response?.statusCode == 401 &&
        !_isPublicPath(request.path) &&
        request.extra[_retryKey] != true &&
        generation != null &&
        _storage.isCurrentSession(generation);
    if (!shouldRefresh) {
      handler.next(err);
      return;
    }

    try {
      final outcome = await _refreshFor(request, generation);
      if (!_storage.isCurrentSession(generation)) {
        handler.next(err);
        return;
      }

      switch (outcome) {
        case RefreshOutcome.ok:
          // Lỗi của chính request retry được trả nguyên, KHÔNG đăng xuất.
          request.extra[_retryKey] = true;
          handler.resolve(await _dio.fetch(request));
          return;
        case RefreshOutcome.invalid:
          // Refresh token bị từ chối → xoá token và báo AuthNotifier đăng
          // xuất, trừ khi user đã đăng nhập phiên khác trong lúc chờ.
          final cleared = await _storage.clearForSession(generation);
          if (cleared && _storage.isCurrentSession(generation + 1)) {
            _onRefreshFailed();
          }
        case RefreshOutcome.network:
          // Mất mạng / timeout / 5xx: giữ token, user vẫn đăng nhập.
          break;
      }
    } on DioException catch (retryError) {
      handler.next(retryError);
      return;
    } catch (_) {
      // Lỗi storage không phải bằng chứng token hỏng — giữ phiên.
    }
    handler.next(err);
  }

  /// Token trong storage đã khác token request dùng → request khác vừa refresh
  /// xong, chỉ cần gửi lại. Không thì refresh (dùng chung nếu đang chạy).
  Future<RefreshOutcome> _refreshFor(RequestOptions request, int generation) async {
    final currentAccess = await _storage.readAccessToken();
    if (!_storage.isCurrentSession(generation)) return RefreshOutcome.network;
    final alreadyRefreshed = currentAccess != null &&
        request.headers['Authorization'] != 'Bearer $currentAccess';
    if (alreadyRefreshed) return RefreshOutcome.ok;
    return _sharedRefresh(generation);
  }

  Future<RefreshOutcome> _sharedRefresh(int generation) {
    final running = _refreshFuture;
    if (running != null && _refreshGeneration == generation) return running;

    _refreshGeneration = generation;
    final future = _attemptRefresh(generation);
    _refreshFuture = future;
    void clearShared() {
      if (identical(_refreshFuture, future)) _refreshFuture = null;
    }

    unawaited(future.then<void>(
      (_) => clearShared(),
      onError: (Object _, StackTrace __) => clearShared(),
    ));
    return future;
  }

  DioException _stale(RequestOptions options) => DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
        message: 'Session changed while request was in flight.',
      );

  Future<RefreshOutcome> _attemptRefresh(int generation) async {
    final refreshToken = await _storage.readRefreshToken();
    if (!_storage.isCurrentSession(generation)) return RefreshOutcome.network;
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
        (a, r) async {
          // Phiên đã đổi trong lúc refresh → không ghi token cũ đè phiên mới.
          await _storage.saveTokensForSession(
            expectedGeneration: generation,
            accessToken: a,
            refreshToken: r,
          );
        },
      );
    } on DioException catch (e) {
      if (isMaintenanceError(e)) _onMaintenance?.call();
      return classifyRefreshError(e);
    } catch (_) {
      return RefreshOutcome.network;
    } finally {
      if (_refreshAdapter == null) bare.close(force: true);
    }
  }
}
