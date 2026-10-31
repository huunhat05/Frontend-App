import 'package:dio/dio.dart';

// ── ApiResponse wrapper ────────────────────────────────────────────────────────
// Represents the backend envelope:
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

// ── ApiException ───────────────────────────────────────────────────────────────
// Thrown by DioAuthRepository for all API-level errors.
// Carries the backend error code (for routing decisions in the UI),
// a human-readable message (from backend, in Vietnamese), and an optional
// field-error map for validation_error responses.

class ApiException implements Exception {
  /// Backend error code string, e.g. 'invalid_credentials', 'otp_expired'.
  final String code;

  /// Human-readable message sourced from the backend (Vietnamese) or a
  /// generic fallback derived from the exception type.
  final String message;

  /// Non-null for validation_error responses.
  /// Map from field name → error message, e.g. {"email": "Email không hợp lệ"}.
  final Map<String, String>? fieldErrors;

  const ApiException({
    required this.code,
    required this.message,
    this.fieldErrors,
  });

  // ── Factory: build from a DioException ──────────────────────────────────────

  factory ApiException.fromDioException(DioException e) {
    // Network / timeout errors have no response.
    if (e.response == null) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const ApiException(
            code: 'network_timeout',
            message: 'Kết nối quá hạn, vui lòng thử lại.',
          );
        case DioExceptionType.connectionError:
          return const ApiException(
            code: 'network_error',
            message: 'Không thể kết nối máy chủ, kiểm tra mạng và thử lại.',
          );
        case DioExceptionType.cancel:
          // Request bị huỷ chủ động (vd phiên đổi giữa chừng) — không phải lỗi
          // người dùng cần quan tâm.
          return const ApiException(
            code: 'request_cancelled',
            message: 'Yêu cầu đã bị huỷ.',
          );
        default:
          // Không truyền e.message thô (thường là tiếng Anh) ra UI.
          return const ApiException(
            code: 'unknown_error',
            message: 'Có lỗi xảy ra, vui lòng thử lại.',
          );
      }
    }

    // Parse the response body — may not be a Map (e.g. HTML proxy errors).
    final dynamic rawData = e.response!.data;
    if (rawData is Map<String, dynamic>) {
      final apiCode = rawData['code'] as String? ?? 'unknown_error';
      final apiMessage =
          rawData['message'] as String? ?? 'Có lỗi xảy ra, vui lòng thử lại.';

      // validation_error carries a Map<String, String> in `result`.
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

    // Non-JSON response (HTML, plain text from proxy/load balancer).
    return ApiException(
      code: 'server_error',
      message: 'Máy chủ trả về lỗi không xác định (HTTP ${e.response!.statusCode}).',
    );
  }

  // ── Friendly message for UI display ─────────────────────────────────────────
  // Prioritises the Vietnamese message from the backend.
  // For validation_error, combines all field messages into one string.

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
