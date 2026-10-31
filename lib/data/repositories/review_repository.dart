import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../constants/app_messages.dart';
import '../api_client.dart';
import '../models/api_response.dart';
import '../models/app_review.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────

abstract interface class ReviewRepository {
  /// GET /reviews/me — đánh giá của user, null nếu chưa đánh giá.
  Future<AppReview?> getMine();

  /// POST /reviews/me/images — upload 1 ảnh tạm (multipart, field `image`,
  /// key dạng `tmp/...`); chỉ được gắn vào đánh giá khi gửi kèm trong
  /// `imageKeys` của [submit]. Ném [ApiException] (các mã cần lưu ý:
  /// review_image_limit_exceeded, image_storage_unavailable, invalid_image).
  Future<ReviewImage> uploadImage(String path);

  /// PUT /reviews/me — mỗi tài khoản 1 đánh giá, gửi lại là ghi đè.
  /// [imageKeys] là danh sách ảnh cuối cùng (tối đa 3). [comment] rỗng → null.
  /// Trả null nếu server không trả lại đánh giá.
  Future<AppReview?> submit({
    required int rating,
    required String comment,
    required List<String> imageKeys,
  });
}

// ── Dio-backed implementation ─────────────────────────────────────────────────

class DioReviewRepository implements ReviewRepository {
  DioReviewRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  @override
  Future<AppReview?> getMine() async {
    try {
      final resp = await _dio.get('/reviews/me');
      final data = resp.data as Map<String, dynamic>;
      return ApiResponse.fromJson(data, AppReview.tryParse).result;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<ReviewImage> uploadImage(String path) async {
    try {
      final imagePart = await MultipartFile.fromFile(
        path,
        filename: 'review_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      final resp = await _dio.post(
        '/reviews/me/images',
        data: FormData.fromMap({'image': imagePart}),
        options: Options(
          sendTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(seconds: 45),
        ),
      );
      final data = resp.data as Map<String, dynamic>;
      final image = ApiResponse.fromJson(data, ReviewImage.tryParse).result;
      if (image == null) {
        throw const ApiException(
          code: 'unknown_error',
          message: AppMessages.imageUploadFailed,
        );
      }
      return image;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<AppReview?> submit({
    required int rating,
    required String comment,
    required List<String> imageKeys,
  }) async {
    try {
      String? appVersion;
      try {
        appVersion = (await PackageInfo.fromPlatform()).version;
      } catch (_) {
        // Không đọc được phiên bản → bỏ trường này, không chặn việc gửi.
      }
      final text = comment.trim();
      final resp = await _dio.put(
        '/reviews/me',
        data: {
          'rating': rating,
          'comment': text.isEmpty ? null : text,
          if (appVersion != null) 'appVersion': appVersion,
          'platform': 'android',
          'imageKeys': imageKeys,
        },
      );
      final data = resp.data as Map<String, dynamic>;
      return ApiResponse.fromJson(data, AppReview.tryParse).result;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
