import 'package:dio/dio.dart';
import '../../constants/app_messages.dart';

// Envelope backend trả về:
//   { "code": "...", "message": "...", "result": <T|null>, "timestamp": "...", "path": "..." }

class ApiResponse<T> {
  final String code;
  final String message;
  final T? result;

  const ApiResponse({
    required this.code,
    required this.message,
    this.result,
  });

  bool get isSuccess => code == 'success';

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T? Function(dynamic json) fromResult,
  ) {
    return ApiResponse<T>(
      code: json['code'] as String? ?? '',
      message: json['message'] as String? ?? '',
      result: json['result'] != null ? fromResult(json['result']) : null,
    );
  }
}

// DioAuthRepository ném ra cho mọi lỗi cấp API. Mang error code của backend
// (để UI điều hướng), message dễ đọc (backend trả tiếng Việt) và map lỗi
// theo field cho validation_error.

class ApiException implements Exception {
  /// Error code của backend, vd 'invalid_credentials', 'otp_expired'.
  final String code;

  /// Message dễ đọc từ backend (tiếng Việt), hoặc fallback chung theo loại
  /// exception.
  final String message;

  /// Chỉ khác null với validation_error.
  /// Map tên field → lỗi, vd {"email": "Email không hợp lệ"}.
  final Map<String, String>? fieldErrors;

  const ApiException({
    required this.code,
    required this.message,
    this.fieldErrors,
  });

  factory ApiException.fromDioException(DioException e) {
    // Lỗi mạng / timeout thì không có response.
    if (e.response == null) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const ApiException(
            code: 'network_timeout',
            message: AppMessages.networkTimeout,
          );
        case DioExceptionType.connectionError:
          return const ApiException(
            code: 'network_error',
            message: AppMessages.networkError,
          );
        case DioExceptionType.cancel:
          // Request bị huỷ chủ động (vd phiên đổi giữa chừng) — không phải lỗi
          // người dùng cần quan tâm.
          return const ApiException(
            code: 'request_cancelled',
            message: AppMessages.requestCancelled,
          );
        default:
          // Không truyền e.message thô (thường là tiếng Anh) ra UI.
          return const ApiException(
            code: 'unknown_error',
            message: AppMessages.genericError,
          );
      }
    }

    // Parse body — có thể không phải Map (vd lỗi HTML từ proxy).
    final dynamic rawData = e.response!.data;
    if (rawData is Map<String, dynamic>) {
      final apiCode = rawData['code'] as String? ?? 'unknown_error';
      final apiMessage =
          rawData['message'] as String? ?? AppMessages.genericError;

      // validation_error mang Map<String, String> trong `result`.
      Map<String, String>? fieldErrors;
      if (apiCode == 'validation_error' && rawData['result'] is Map) {
        fieldErrors = Map<String, String>.from(
          (rawData['result'] as Map).map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ),
        );
      }

      return ApiException(
        code: apiCode,
        message: apiMessage,
        fieldErrors: fieldErrors,
      );
    }

    // Response không phải JSON (HTML, plain text từ proxy/load balancer).
    return ApiException(
      code: 'server_error',
      message: AppMessages.unknownServerError(e.response!.statusCode),
    );
  }

  // Ưu tiên message tiếng Việt từ backend.
  // Với validation_error, gộp mọi message của field thành một chuỗi.

  String get friendlyMessage {
    if (fieldErrors != null && fieldErrors!.isNotEmpty) {
      return fieldErrors!.values.join('\n');
    }
    return message;
  }

  /// True khi request bị huỷ chủ động (UI có thể bỏ qua, không cần toast).
  bool get isCancelled => code == 'request_cancelled';

  @override
  String toString() => 'ApiException(code: $code, message: $message)';
}
