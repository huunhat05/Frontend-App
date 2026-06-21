import 'package:dio/dio.dart';

// ── Base URL ──────────────────────────────────────────────────────────────────
// Set this to your backend URL before wiring real endpoints.
// Use a build-flavor constant or --dart-define for environment-specific values.
const String kApiBaseUrl = 'https://api.snaf.app/v1';

// ── Api client skeleton ───────────────────────────────────────────────────────
// This is the seam. When you are ready to call real endpoints:
//   1. Inject ApiClient via a provider below.
//   2. Replace SharedPrefsAuthRepository with a DioAuthRepository
//      that calls apiClient.post('/auth/login', …).
//   3. All other files stay the same.

class ApiClient {
  ApiClient({String? baseUrl})
      : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? kApiBaseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

  final Dio _dio;

  // Expose the Dio instance for repository implementations.
  Dio get dio => _dio;

  // TODO: add auth-header interceptor here before wiring real endpoints.
}
