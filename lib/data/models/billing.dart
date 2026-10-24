/// Chu kỳ thanh toán gói Pro + giá hiển thị.
///
/// Giá ở đây chỉ để HIỂN THỊ; số tiền thật do backend trả trong
/// [CheckoutSession.amount] khi tạo đơn (tránh tin giá từ client).
enum BillingCycle {
  monthly('MONTHLY', 69000, 1),
  yearly('YEARLY', 559000, 12);

  final String apiValue;
  final int price;
  final int months;
  const BillingCycle(this.apiValue, this.price, this.months);

  int get perMonth => (price / months).round();

  /// % tiết kiệm so với trả theo tháng cả năm.
  int get savePercent {
    final full = BillingCycle.monthly.price * months;
    return ((full - price) * 100 / full).round();
  }

  String get label => this == monthly ? 'Gói tháng' : 'Gói năm';
  String get periodLabel => this == monthly ? '/tháng' : '/năm';

  static BillingCycle? fromApi(Object? v) {
    for (final c in values) {
      if (c.apiValue == v) return c;
    }
    return null;
  }
}

/// Giá 1 gói theo từng user (GET /billing/plans) — server quyết định, có thể
/// đang giảm giá lần nạp đầu.
class PlanPrice {
  final BillingCycle cycle;
  final int amount;
  final int originalAmount;
  final int discountPercent;
  final String? promoLabel;

  const PlanPrice({
    required this.cycle,
    required this.amount,
    required this.originalAmount,
    this.discountPercent = 0,
    this.promoLabel,
  });

  /// Giá niêm yết, không ưu đãi.
  PlanPrice.listed(this.cycle)
      : amount = cycle.price,
        originalAmount = cycle.price,
        discountPercent = 0,
        promoLabel = null;

  bool get isDiscounted => discountPercent > 0 && amount < originalAmount;

  /// Giá/tháng theo giá thực trả.
  int get perMonth => (amount / cycle.months).round();
}

class PlanPricing {
  final Map<BillingCycle, PlanPrice> plans;

  /// % giảm lần nạp đầu (gói tháng) nếu user đủ điều kiện và admin đang bật.
  final int? firstPurchaseDiscountPercent;

  const PlanPricing({required this.plans, this.firstPurchaseDiscountPercent});

  /// Dùng khi chưa tải được /billing/plans (backend cũ, mất mạng).
  static final fallback = PlanPricing(plans: {
    for (final c in BillingCycle.values) c: PlanPrice.listed(c),
  });

  PlanPrice operator [](BillingCycle c) => plans[c] ?? PlanPrice.listed(c);

  factory PlanPricing.fromJson(Map<String, dynamic> json) {
    final plans = {for (final c in BillingCycle.values) c: PlanPrice.listed(c)};
    for (final p in (json['plans'] as List? ?? const [])) {
      if (p is! Map) continue;
      final cycle = BillingCycle.fromApi(p['cycle']);
      if (cycle == null) continue;
      final amount = (p['amount'] as num?)?.toInt() ?? cycle.price;
      plans[cycle] = PlanPrice(
        cycle: cycle,
        amount: amount,
        originalAmount: (p['originalAmount'] as num?)?.toInt() ?? amount,
        discountPercent: (p['discountPercent'] as num?)?.toInt() ?? 0,
        promoLabel: p['promoLabel'] as String?,
      );
    }
    final pct = (json['firstPurchaseDiscountPercent'] as num?)?.toInt();
    return PlanPricing(
      plans: plans,
      firstPurchaseDiscountPercent: pct != null && pct > 0 ? pct : null,
    );
  }
}

/// Phương thức thanh toán: cổng thanh toán VN, dùng chung mọi nền tảng.
enum PaymentMethod {
  bankQr('BANK_QR'),
  momo('MOMO'),
  vnpay('VNPAY');

  final String apiValue;
  const PaymentMethod(this.apiValue);

  /// Cổng hiển thị QR ngay trong app (không chuyển trang).
  bool get showsQr => this == bankQr;

  String get title => switch (this) {
        bankQr => 'Chuyển khoản QR',
        momo => 'Ví MoMo',
        vnpay => 'VNPay',
      };

  String get subtitle => switch (this) {
        bankQr => 'Quét VietQR bằng app ngân hàng bất kỳ, xác nhận tự động',
        momo => 'Thanh toán bằng ví MoMo',
        vnpay => 'Thẻ ATM, Visa/Master hoặc QR VNPay',
      };

  /// Phương thức khả dụng (giống nhau trên mọi nền tảng). MoMo/VNPay giữ trong
  /// enum cho tương lai nhưng chưa mở cho người dùng.
  static List<PaymentMethod> available() => const [bankQr];
}

enum CheckoutStatus {
  pending('PENDING'),
  paid('PAID'),
  expired('EXPIRED'),
  canceled('CANCELED');

  final String apiValue;
  const CheckoutStatus(this.apiValue);

  static CheckoutStatus fromApi(String? v) {
    for (final s in CheckoutStatus.values) {
      if (s.apiValue == v) return s;
    }
    return CheckoutStatus.pending;
  }
}

/// Đơn thanh toán — POST /billing/checkout.
///
/// Với [PaymentMethod.bankQr]: backend trả [qrPayload] (chuỗi VietQR) + thông
/// tin chuyển khoản; [qrImageUrl] là ảnh QR dự phòng khi không có [qrPayload].
/// Với MoMo/VNPay (chưa mở): [redirectUrl] tới trang của cổng.
///
/// Hạn mã KHÔNG tin đồng hồ máy: backend nên trả [expiresInSeconds] (số giây
/// còn lại tại thời điểm trả response) và/hoặc [serverTime]; client quy ra mốc
/// hết hạn theo đồng hồ máy ([localDeadline]). Trạng thái "expired" thật sự
/// luôn do server quyết định (GET /billing/checkout/{id}).
class CheckoutSession {
  final String id;
  final BillingCycle cycle;
  final PaymentMethod method;
  final int amount;

  /// Giá gốc trước ưu đãi (= [amount] nếu không giảm).
  final int originalAmount;
  final int discountPercent;
  final DateTime expiresAt;

  /// Số giây còn lại tại lúc server trả response (ưu tiên dùng).
  final int? expiresInSeconds;

  /// Giờ server lúc trả response — dùng tính chênh lệch với [expiresAt].
  final DateTime? serverTime;

  /// Giờ máy lúc nhận session (mốc để cộng [expiresInSeconds]).
  final DateTime receivedAt;
  final String? qrPayload;
  final String? qrImageUrl;
  final String? redirectUrl;
  final String? bankName;
  final String? accountNumber;
  final String? accountName;
  final String? transferNote;

  CheckoutSession({
    required this.id,
    required this.cycle,
    required this.method,
    required this.amount,
    int? originalAmount,
    this.discountPercent = 0,
    required this.expiresAt,
    this.expiresInSeconds,
    this.serverTime,
    DateTime? receivedAt,
    this.qrPayload,
    this.qrImageUrl,
    this.redirectUrl,
    this.bankName,
    this.accountNumber,
    this.accountName,
    this.transferNote,
  })  : originalAmount = originalAmount ?? amount,
        receivedAt = receivedAt ?? DateTime.now();

  /// Mốc hết hạn theo đồng hồ máy, không phụ thuộc máy chạy lệch giờ:
  /// expiresInSeconds > (expiresAt - serverTime) > expiresAt (cũ).
  DateTime get localDeadline {
    if (expiresInSeconds != null) {
      return receivedAt.add(Duration(seconds: expiresInSeconds!));
    }
    if (serverTime != null) {
      return receivedAt.add(expiresAt.difference(serverTime!));
    }
    return expiresAt;
  }

  factory CheckoutSession.fromJson(Map<String, dynamic> json) {
    BillingCycle cycle = BillingCycle.monthly;
    for (final c in BillingCycle.values) {
      if (c.apiValue == json['cycle']) cycle = c;
    }
    PaymentMethod method = PaymentMethod.bankQr;
    for (final m in PaymentMethod.values) {
      if (m.apiValue == json['method']) method = m;
    }
    final st = json['serverTime'];
    final rc = json['receivedAt'];
    return CheckoutSession(
      id: json['id'] as String,
      cycle: cycle,
      method: method,
      amount: (json['amount'] as num).toInt(),
      originalAmount: (json['originalAmount'] as num?)?.toInt(),
      discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt(),
      serverTime: st is String ? DateTime.tryParse(st) : null,
      receivedAt: rc is String ? DateTime.tryParse(rc) : null,
      qrPayload: json['qrPayload'] as String?,
      qrImageUrl: json['qrImageUrl'] as String?,
      redirectUrl: json['redirectUrl'] as String?,
      bankName: json['bankName'] as String?,
      accountNumber: json['accountNumber'] as String?,
      accountName: json['accountName'] as String?,
      transferNote: json['transferNote'] as String?,
    );
  }

  /// Dùng để lưu local (khôi phục khi app bị kill). Khớp [CheckoutSession.fromJson].
  Map<String, dynamic> toJson() => {
        'id': id,
        'cycle': cycle.apiValue,
        'method': method.apiValue,
        'amount': amount,
        'originalAmount': originalAmount,
        'discountPercent': discountPercent,
        'expiresAt': expiresAt.toIso8601String(),
        if (expiresInSeconds != null) 'expiresInSeconds': expiresInSeconds,
        if (serverTime != null) 'serverTime': serverTime!.toIso8601String(),
        'receivedAt': receivedAt.toIso8601String(),
        'qrPayload': qrPayload,
        'qrImageUrl': qrImageUrl,
        'redirectUrl': redirectUrl,
        'bankName': bankName,
        'accountNumber': accountNumber,
        'accountName': accountName,
        'transferNote': transferNote,
      };
}

/// 559000 → "559.000đ".
String formatVnd(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  buf.write('đ');
  return buf.toString();
}
