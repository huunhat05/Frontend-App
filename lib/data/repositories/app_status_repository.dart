import 'package:dio/dio.dart';
import '../api_client.dart';
import '../models/api_response.dart';
import '../models/app_status.dart';

abstract interface class AppStatusRepository {
  /// Lấy app status hiện tại từ backend.
  ///
  /// [currentVersion] là optional. Có thì backend trả kèm thông tin update;
  /// không có thì [AppStatus.update] sẽ null.
  ///
  /// Ném [ApiException] khi lỗi mạng hoặc server.
  /// Caller tự quyết định hiện lỗi hay fallback về state an toàn.
  Future<AppStatus> fetchStatus({String? currentVersion});
}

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
