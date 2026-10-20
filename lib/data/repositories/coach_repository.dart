import 'package:dio/dio.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/coach_message.dart';

/// AI Coach — trò chuyện dinh dưỡng với AI, lưu lịch sử ở backend
/// (bảng `coach_messages`). Xem contract §3.
abstract interface class CoachRepository {
  /// GET /coach/messages?before=&limit= — trang lịch sử chat, cũ → mới trong
  /// trang. [before] là id tin nhắn cũ nhất đang có (cursor phân trang lùi).
  Future<CoachMessagesPage> getMessages({String? before, int limit = 30});

  /// POST /coach/messages — gửi tin nhắn, nhận lại cả 2 tin nhắn (user + AI).
  /// Ném [ApiException] nếu AI lỗi hoặc vượt hạn mức
  /// (`ai_coach_limit_exceeded`) — không tin nào được lưu trong trường hợp đó.
  Future<SendCoachMessageResult> sendMessage(String content);

  /// DELETE /coach/messages — xoá toàn bộ lịch sử chat của user.
  Future<void> clearHistory();
}

class DioCoachRepository implements CoachRepository {
  DioCoachRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  @override
  Future<CoachMessagesPage> getMessages({String? before, int limit = 30}) async {
    try {
      final resp = await _dio.get(
        '/coach/messages',
        queryParameters: {
          'limit': limit,
          if (before != null) 'before': before,
        },
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) => CoachMessagesPage.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<SendCoachMessageResult> sendMessage(String content) async {
    try {
      final resp = await _dio.post(
        '/coach/messages',
        data: {'content': content},
        // Gọi AI thường 3-8s, nhưng backend có thể gọi lại Gemini khi lỗi (tối
        // đa ~40s) — chờ lâu hơn backend để luôn nhận được kết quả/lỗi rõ ràng.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      final data = resp.data as Map<String, dynamic>;
      final apiResponse = ApiResponse.fromJson(
        data,
        (json) =>
            SendCoachMessageResult.fromJson(json as Map<String, dynamic>),
      );
      return apiResponse.result!;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  @override
  Future<void> clearHistory() async {
    try {
      await _dio.delete('/coach/messages');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
