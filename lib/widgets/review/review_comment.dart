// Danh sách lựa chọn nhanh + ghép/tách comment gửi lên backend (chỉ có 1 trường).

const kReviewMaxComment = 1000;

const kReviewLikes = [
  'AI nhận diện chuẩn',
  'Dễ dùng',
  'Giao diện đẹp',
  'AI Coach hữu ích',
  'Theo dõi tiện',
];
const kReviewIssues = [
  'AI nhận diện sai món',
  'Calo chưa chính xác',
  'App chậm',
  'Khó dùng',
  'Thiếu món Việt',
  'Giá Pro cao',
];

const kReviewSep = ' — ';

/// Ghép lựa chọn nhanh + góp ý thành 1 comment (backend chỉ có 1 trường).
String joinReviewComment(List<String> tags, String text) {
  final joined = [
    tags.join(', '),
    text.trim(),
  ].where((s) => s.isNotEmpty).join(kReviewSep);
  return joined.length > kReviewMaxComment
      ? joined.substring(0, kReviewMaxComment)
      : joined;
}

/// Tách ngược comment cũ → lựa chọn nhanh (nếu khớp danh sách) + phần góp ý còn lại.
({List<String> tags, String text}) splitReviewComment(String? comment) {
  if (comment == null || comment.isEmpty) return (tags: const [], text: '');
  final i = comment.indexOf(kReviewSep);
  final head = i >= 0 ? comment.substring(0, i) : comment;
  final parts = head.split(', ');
  const known = {...kReviewLikes, ...kReviewIssues};
  if (!parts.every(known.contains)) return (tags: const [], text: comment);
  return (
    tags: parts,
    text: i >= 0 ? comment.substring(i + kReviewSep.length) : '',
  );
}
