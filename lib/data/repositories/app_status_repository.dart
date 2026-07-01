import 'package:dio/dio.dart';
import '../api_client.dart';
import '../models/api_response.dart';
import '../models/app_status.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class AppStatusRepository {
  /// Fetches the current app status from the backend.
  ///
  /// [currentVersion] is optional.  When provided the backend includes update
  /// information in the response; when omitted [AppStatus.update] will be null.
  ///
  /// Throws [ApiException] on any network or server error.
  /// Callers decide whether to surface the error or fall back to a safe state.
  Future<AppStatus> fetchStatus({String? currentVersion});
}

// ── Dio-backed implementation ─────────────────────────────────────────────────

class DioAppStatusRepository implements AppStatusRepository {
  DioAppStatusRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  @override
  Future<AppStatus> fetchStatus({String? currentVersion}) async {
    try {
      final queryParameters = <String, dynamic>{};
      if (currentVersion != null) {
        queryParameters['currentVersion'] = currentVersion;
      }

      final resp = await _dio.get(
        '/app/status',
        queryParameters: queryParameters.isNotEmpty ? queryParameters : null,
      );

      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => AppStatus.fromJson(json as Map<String, dynamic>),
      );

      return apiResponse.result ?? AppStatus.benign();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
