import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/health_profile.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class ProfileRepository {
  /// GET /profile — luôn 200 kể cả hồ sơ chưa hoàn thiện (field null,
  /// completed=false). Ném [ApiException] chỉ khi lỗi mạng/máy chủ.
  Future<HealthProfile> getProfile();

  /// PUT /profile — upsert hồ sơ, trả lại hồ sơ + targets mới.
  Future<HealthProfile> updateProfile(ProfileUpdateInput input);

  /// PUT /weights/{date} — cập nhật cân nặng của một ngày cụ thể.
  Future<WeightLogEntry> updateWeight(DateTime date, double weightKg);
}

// ── Dio-backed implementation ─────────────────────────────────────────────────

class DioProfileRepository implements ProfileRepository {
  DioProfileRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  static final _dateFormat = DateFormat('yyyy-MM-dd');

  @override
  Future<HealthProfile> getProfile() async {
    try {
      final resp = await _dio.get('/profile');
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => HealthProfile.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<HealthProfile> updateProfile(ProfileUpdateInput input) async {
    try {
      final resp = await _dio.put('/profile', data: input.toJson());
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => HealthProfile.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<WeightLogEntry> updateWeight(DateTime date, double weightKg) async {
    try {
      final dateStr = _dateFormat.format(date);
      final resp = await _dio.put(
        '/weights/$dateStr',
        data: {'weightKg': weightKg},
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => WeightLogEntry.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
