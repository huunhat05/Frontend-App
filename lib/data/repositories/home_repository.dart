import 'package:dio/dio.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/home_summary.dart';
import 'nutrition_repository.dart' show formatApiDate;

abstract interface class HomeRepository {
  /// GET /home?date=yyyy-MM-dd — [today] là "hôm nay" theo giờ máy.
  Future<HomeSummary> getSummary(DateTime today);
}

class DioHomeRepository implements HomeRepository {
  DioHomeRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<HomeSummary> getSummary(DateTime today) async {
    try {
      final resp = await _apiClient.dio.get(
        '/home',
        queryParameters: {'date': formatApiDate(today)},
      );
      final apiResponse = ApiResponse.fromJson(
        resp.data as Map<String, dynamic>,
        (json) => HomeSummary.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
