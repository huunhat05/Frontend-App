/// Gói Free/Pro + hạn mức hôm nay — GET /me/entitlements.
///
/// Mọi con số đến từ backend (app.plans trong application.yaml), app KHÔNG
/// hard-code hạn mức, chỉ hiển thị và khoá trước cho mượt. Backend vẫn là
/// nơi chặn thật (429 *_limit_exceeded / 403 pro_required).
enum PlanType {
  free('FREE'),
  pro('PRO');

  final String apiValue;
  const PlanType(this.apiValue);

  static PlanType fromApi(String? v) => v == 'PRO' ? PlanType.pro : PlanType.free;
}

/// Nguồn của gói Pro hiện tại: admin cấp / thanh toán.
enum PlanSource {
  admin('ADMIN'),
  payment('PAYMENT');

  final String apiValue;
  const PlanSource(this.apiValue);

  static PlanSource? fromApi(String? v) {
    for (final s in PlanSource.values) {
      if (s.apiValue == v) return s;
    }
    return null;
  }
}

class Quota {
  final int limit;
  final int used;
  final int remaining;

  const Quota({required this.limit, required this.used, required this.remaining});

  bool get exhausted => remaining <= 0;

  factory Quota.fromJson(Map<String, dynamic>? json) => Quota(
        limit: (json?['limit'] as num?)?.toInt() ?? 0,
        used: (json?['used'] as num?)?.toInt() ?? 0,
        remaining: (json?['remaining'] as num?)?.toInt() ?? 0,
      );

  Quota consume() => Quota(
        limit: limit,
        used: (used + 1).clamp(0, limit),
        remaining: (remaining - 1).clamp(0, limit),
      );
}

class Entitlements {
  final PlanType plan;
  final PlanSource? source;
  final DateTime? expiresAt;
  final Quota photoAnalysis;
  final Quota suggestion;
  final Quota coach;

  /// Số ngày nhật ký được xem (tính cả hôm nay). 0 = không giới hạn.
  final int historyDays;

  /// Số ngày lịch sử chat AI Coach được xem lại. 0 = không giới hạn.
  final int coachHistoryDays;

  const Entitlements({
    required this.plan,
    this.source,
    this.expiresAt,
    required this.photoAnalysis,
    required this.suggestion,
    required this.coach,
    required this.historyDays,
    required this.coachHistoryDays,
  });

  bool get isPro => plan == PlanType.pro;

  /// Ngày cũ nhất được xem nhật ký, null nếu không giới hạn.
  DateTime? get oldestViewableDate {
    if (historyDays <= 0) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - (historyDays - 1));
  }

  bool canViewDate(DateTime date) {
    final oldest = oldestViewableDate;
    if (oldest == null) return true;
    return !DateTime(date.year, date.month, date.day).isBefore(oldest);
  }

  factory Entitlements.fromJson(Map<String, dynamic> json) => Entitlements(
        plan: PlanType.fromApi(json['plan'] as String?),
        source: PlanSource.fromApi(json['source'] as String?),
        expiresAt: json['expiresAt'] == null
            ? null
            : DateTime.tryParse(json['expiresAt'] as String),
        photoAnalysis: Quota.fromJson(json['photoAnalysis'] as Map<String, dynamic>?),
        suggestion: Quota.fromJson(json['suggestion'] as Map<String, dynamic>?),
        coach: Quota.fromJson(json['coach'] as Map<String, dynamic>?),
        historyDays: (json['historyDays'] as num?)?.toInt() ?? 0,
        coachHistoryDays: (json['coachHistoryDays'] as num?)?.toInt() ?? 0,
      );

  Entitlements copyWith({Quota? photoAnalysis, Quota? suggestion, Quota? coach}) =>
      Entitlements(
        plan: plan,
        source: source,
        expiresAt: expiresAt,
        photoAnalysis: photoAnalysis ?? this.photoAnalysis,
        suggestion: suggestion ?? this.suggestion,
        coach: coach ?? this.coach,
        historyDays: historyDays,
        coachHistoryDays: coachHistoryDays,
      );
}
