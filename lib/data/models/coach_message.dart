/// Vai trò của tin nhắn trong hội thoại AI Coach.
enum CoachRole {
  user('USER'),
  assistant('ASSISTANT');

  final String apiValue;
  const CoachRole(this.apiValue);

  static CoachRole fromApi(String? value) {
    for (final r in CoachRole.values) {
      if (r.apiValue == value) return r;
    }
    return CoachRole.assistant;
  }
}

/// Một tin nhắn trong lịch sử chat AI Coach.
class CoachMessage {
  final String id;
  final CoachRole role;
  final String content;
  final DateTime createdAt;

  /// Trạng thái cục bộ (không đến từ backend) — true nếu gửi thất bại và
  /// đang chờ user bấm "Thử lại". Không set khi parse từ JSON.
  final bool failed;

  /// true nếu đây là bubble đang chờ phản hồi AI (optimistic), chưa có id
  /// thật từ backend.
  final bool pending;

  const CoachMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.failed = false,
    this.pending = false,
  });

  factory CoachMessage.fromJson(Map<String, dynamic> json) {
    return CoachMessage(
      id: json['id'] as String? ?? '',
      role: CoachRole.fromApi(json['role'] as String?),
      content: json['content'] as String? ?? '',
      // Backend trả kèm offset múi giờ (vd ...T07:52:00Z) → đổi về giờ máy.
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }

  CoachMessage copyWith({bool? failed, bool? pending}) {
    return CoachMessage(
      id: id,
      role: role,
      content: content,
      createdAt: createdAt,
      failed: failed ?? this.failed,
      pending: pending ?? this.pending,
    );
  }
}

/// Kết quả GET /coach/messages — trang lịch sử chat (cũ → mới trong trang).
class CoachMessagesPage {
  final List<CoachMessage> items;
  final bool hasMore;
  final int remainingToday;
  final int dailyLimit;

  /// true khi còn tin nhắn cũ hơn nhưng gói Free không được xem lại.
  final bool historyLocked;

  const CoachMessagesPage({
    required this.items,
    required this.hasMore,
    required this.remainingToday,
    required this.dailyLimit,
    this.historyLocked = false,
  });

  factory CoachMessagesPage.fromJson(Map<String, dynamic> json) {
    final itemsJson = json['items'] as List<dynamic>? ?? const [];
    return CoachMessagesPage(
      items: itemsJson
          .map((e) => CoachMessage.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasMore: json['hasMore'] as bool? ?? false,
      remainingToday: (json['remainingToday'] as num?)?.toInt() ?? 0,
      dailyLimit: (json['dailyLimit'] as num?)?.toInt() ?? 0,
      historyLocked: json['historyLocked'] as bool? ?? false,
    );
  }
}

/// Kết quả POST /coach/messages.
class SendCoachMessageResult {
  final CoachMessage userMessage;
  final CoachMessage assistantMessage;
  final int remainingToday;

  const SendCoachMessageResult({
    required this.userMessage,
    required this.assistantMessage,
    required this.remainingToday,
  });

  factory SendCoachMessageResult.fromJson(Map<String, dynamic> json) {
    return SendCoachMessageResult(
      userMessage:
          CoachMessage.fromJson(json['userMessage'] as Map<String, dynamic>),
      assistantMessage: CoachMessage.fromJson(
          json['assistantMessage'] as Map<String, dynamic>),
      remainingToday: (json['remainingToday'] as num?)?.toInt() ?? 0,
    );
  }
}
