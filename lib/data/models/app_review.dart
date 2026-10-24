// ── Đánh giá app (GET/PUT /reviews/me) ────────────────────────────────────────

/// Ảnh đính kèm của đánh giá. [url] là URL có chữ ký từ server (có thể null
/// khi server chưa bật lưu ảnh) — [key] mới là thứ gửi lại khi cập nhật.
class ReviewImage {
  final String key;
  final String? url;

  const ReviewImage({required this.key, this.url});

  static ReviewImage? tryParse(dynamic json) {
    if (json is! Map || json['key'] is! String) return null;
    final url = json['url'];
    return ReviewImage(key: json['key'] as String, url: url is String ? url : null);
  }
}

/// Đánh giá của user (mỗi tài khoản 1 đánh giá, gửi lại là ghi đè).
class AppReview {
  final int rating;
  final String? comment;
  final List<ReviewImage> images;
  final String? updatedAt;

  const AppReview({
    required this.rating,
    this.comment,
    this.images = const [],
    this.updatedAt,
  });

  /// GET /reviews/me trả `result = null` khi chưa đánh giá → trả null.
  static AppReview? tryParse(dynamic json) {
    if (json is! Map || json['rating'] is! num) return null;
    final comment = json['comment'];
    final updatedAt = json['updatedAt'];
    final rawImages = json['images'];
    return AppReview(
      rating: (json['rating'] as num).toInt(),
      comment: comment is String ? comment : null,
      images: [
        if (rawImages is List)
          for (final raw in rawImages)
            if (ReviewImage.tryParse(raw) case final image?) image,
      ],
      updatedAt: updatedAt is String ? updatedAt : null,
    );
  }
}
