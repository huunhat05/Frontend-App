import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/app_review.dart';
import '../../theme/app_colors.dart';
import '../../utils/picked_image.dart';

// Ảnh đính kèm đánh giá (≤ 3): chọn là upload ngay (POST /reviews/me/images →
// key tmp/...), thu nhỏ + bỏ EXIF trên máy trước khi gửi. Ô lỗi có "Thử lại";
// ảnh cũ của đánh giá hiện bằng URL có chữ ký từ server.

const kMaxReviewImages = 3;
// Ảnh chụp màn hình cần đọc được chữ → cạnh dài 1600 thay vì 1024 như ảnh món.
const _kMaxSide = 1600;
const _kQuality = 85;
const _kTile = 76.0;
// Nút xoá: chấm 24px nhìn thấy, vùng chạm 44px, nhô ra ngoài góc ô 12px.
const _kBleed = 12.0;

const _kMuted = AppColors.textSecondary;
const _kSubtle = AppColors.lavenderHint;

enum AttachmentStatus { uploading, ready, error }

class Attachment {
  final int id;
  String? key;

  /// Ảnh xem trước: file trên máy (ảnh mới chọn) hoặc URL server (ảnh cũ).
  final String? previewPath;
  final String? previewUrl;

  /// File gốc người dùng chọn — giữ để "Thử lại".
  final String? sourcePath;
  AttachmentStatus status;

  Attachment({
    required this.id,
    this.key,
    this.previewPath,
    this.previewUrl,
    this.sourcePath,
    required this.status,
  });
}

/// Quản lý danh sách ảnh đính kèm + upload. [onError]/[onInfo] báo toast —
/// controller không giữ BuildContext.
class ReviewAttachments extends ChangeNotifier {
  ReviewAttachments({
    required this.upload,
    required this.onError,
    required this.onInfo,
    List<ReviewImage> initial = const [],
  }) : _items = _fromReview(initial);

  /// Upload 1 ảnh (đường dẫn file đã nén) → key tmp/... của server.
  final Future<ReviewImage> Function(String path) upload;
  final void Function(String message) onError;
  final void Function(String message) onInfo;

  List<Attachment> _items;
  int _seq = 0;
  bool _disposed = false;

  static List<Attachment> _fromReview(List<ReviewImage> images) => [
        for (var i = 0; i < images.length; i++)
          Attachment(
            id: -(i + 1),
            key: images[i].key,
            previewUrl: images[i].url,
            status: AttachmentStatus.ready,
          ),
      ];

  List<Attachment> get items => List.unmodifiable(_items);
  bool get uploading =>
      _items.any((a) => a.status == AttachmentStatus.uploading);
  int get failed =>
      _items.where((a) => a.status == AttachmentStatus.error).length;

  /// Key các ảnh đã upload xong — danh sách gửi kèm khi submit.
  List<String> get keys => [
        for (final a in _items)
          if (a.status == AttachmentStatus.ready && a.key != null) a.key!,
      ];

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Thêm ảnh đã chọn (đường dẫn file) và upload ngay.
  void add(List<String> paths) {
    final room = kMaxReviewImages - _items.length;
    if (paths.length > room) {
      onInfo(AppMessages.maxReviewImages(kMaxReviewImages));
    }
    final fresh = [
      for (final p in paths.take(room < 0 ? 0 : room))
        Attachment(
          id: ++_seq,
          previewPath: p,
          sourcePath: p,
          status: AttachmentStatus.uploading,
        ),
    ];
    if (fresh.isEmpty) return;
    _items = [..._items, ...fresh];
    _notify();
    for (final a in fresh) {
      _upload(a);
    }
  }

  void retry(int id) {
    final a = _find(id);
    if (a == null || a.sourcePath == null) return;
    a.status = AttachmentStatus.uploading;
    _notify();
    _upload(a);
  }

  void remove(int id) {
    _items = _items.where((a) => a.id != id).toList();
    _notify();
  }

  /// Đánh giá cũ tải xong sau khi mở sheet → hiện ảnh của nó.
  void reset(List<ReviewImage> images) {
    _items = _fromReview(images);
    _notify();
  }

  Attachment? _find(int id) {
    for (final a in _items) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> _upload(Attachment a) async {
    String? tempPath;
    try {
      tempPath = await _compress(a.sourcePath!);
      final image = await upload(tempPath);
      if (_find(a.id) == null) return; // đã bị xoá trong lúc upload
      a.key = image.key;
      a.status = AttachmentStatus.ready;
      _notify();
    } catch (e) {
      final code = e is ApiException ? e.code : '';
      // Hết lượt / server chưa bật lưu ảnh: thử lại cũng vô ích → bỏ ô, báo lý do.
      if (code == 'review_image_limit_exceeded' ||
          code == 'image_storage_unavailable' ||
          code == 'invalid_image') {
        remove(a.id);
      } else if (_find(a.id) != null) {
        a.status = AttachmentStatus.error;
        _notify();
      }
      if (_disposed) return;
      onError(e is ApiException
          ? e.friendlyMessage
          : AppMessages.imageUploadFailed);
    } finally {
      if (tempPath != null && tempPath != a.sourcePath) {
        try {
          await File(tempPath).delete();
        } catch (_) {}
      }
    }
  }

  /// Thu nhỏ cạnh dài ≤ 1600px, JPEG 85, bỏ EXIF (GPS). Nén thất bại thì ném
  /// lỗi (ô "Thử lại") thay vì gửi ảnh gốc còn nguyên EXIF.
  Future<String> _compress(String source) async {
    final tempDir = await getTemporaryDirectory();
    final target =
        '${tempDir.path}/snaf_review_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final result = await FlutterImageCompress.compressAndGetFile(
      source,
      target,
      minWidth: _kMaxSide,
      minHeight: _kMaxSide,
      quality: _kQuality,
      keepExif: false,
      format: CompressFormat.jpeg,
    );
    if (result == null) throw StateError('compress_failed');
    return result.path;
  }
}

/// Lưới ảnh đính kèm: tiêu đề + đếm n/3, các ô 76px, ô "Thêm ảnh", ghi chú
/// riêng tư. Rebuild theo [controller].
class AttachmentGrid extends StatelessWidget {
  final ReviewAttachments controller;
  final String hint;

  /// Gọi khi người dùng thêm/xoá ảnh (để sheet đánh dấu "đã chạm").
  final VoidCallback onTouched;

  const AttachmentGrid({
    super.key,
    required this.controller,
    required this.hint,
    required this.onTouched,
  });

  Future<void> _pick(BuildContext context) async {
    final room = kMaxReviewImages - controller.items.length;
    if (room <= 0) return;
    try {
      final picker = ImagePicker();
      // pickMultiImage yêu cầu limit >= 2 → còn 1 chỗ thì chọn đơn.
      final List<XFile> files;
      if (room == 1) {
        final f = await picker.pickImage(source: ImageSource.gallery);
        files = f == null ? const [] : [f];
      } else {
        files = await picker.pickMultiImage(limit: room);
      }
      if (files.isEmpty) return;
      onTouched();
      controller.add([for (final f in files) f.path]);
    } catch (_) {
      controller.onError(AppMessages.galleryOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.items;
        final full = items.length >= kMaxReviewImages;
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text.rich(
                    TextSpan(
                      text: 'Ảnh đính kèm ',
                      style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _kMuted),
                      children: [
                        TextSpan(
                          text: '(không bắt buộc)',
                          style: GoogleFonts.inter(
                              fontWeight: FontWeight.w500, color: _kSubtle),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${items.length}/$kMaxReviewImages',
                    style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _kSubtle),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                children: [
                  for (var i = 0; i < items.length; i++)
                    _Tile(
                      key: ValueKey(items[i].id),
                      item: items[i],
                      index: i,
                      onRetry: () => controller.retry(items[i].id),
                      onRemove: () {
                        onTouched();
                        controller.remove(items[i].id);
                      },
                    ),
                  if (!full) _AddTile(onTap: () => _pick(context)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.lock_outline_rounded,
                        size: 13, color: AppColors.lavenderFaint),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      hint,
                      style: GoogleFonts.inter(
                          fontSize: 11.5,
                          height: 1.45,
                          color: AppColors.reviewHint),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Ô 88x88: ảnh 76px nằm góc dưới-trái, chừa 12px phía trên/phải cho nút xoá
/// nhô ra (Stack không nhận chạm ngoài vùng của nó nên phải chừa chỗ thật).
class _Slot extends StatelessWidget {
  final Widget tile;
  final Widget? badge;
  const _Slot({required this.tile, this.badge});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _kTile + _kBleed,
      height: _kTile + _kBleed,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            width: _kTile,
            height: _kTile,
            child: tile,
          ),
          if (badge != null) Positioned(top: 0, right: 0, child: badge!),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final Attachment item;
  final int index;
  final VoidCallback onRetry;
  final VoidCallback onRemove;

  const _Tile({
    super.key,
    required this.item,
    required this.index,
    required this.onRetry,
    required this.onRemove,
  });

  Widget _preview() {
    const broken = Center(
      child: Icon(Icons.broken_image_outlined, size: 24, color: AppColors.lavenderFaint),
    );
    if (item.previewPath != null) {
      return pickedImage(
        item.previewPath!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => broken,
      );
    }
    if (item.previewUrl != null) {
      return Image.network(
        item.previewUrl!,
        fit: BoxFit.cover,
        cacheWidth: 228,
        errorBuilder: (_, __, ___) => broken,
      );
    }
    return broken;
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return _Slot(
      tile: Semantics(
        image: true,
        label: 'Ảnh đính kèm ${index + 1}',
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.neuLavenderCard,
                borderRadius: radius,
                border: Border.all(color: AppColors.lavenderLine),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: _preview(),
              ),
            ),
            if (item.status == AttachmentStatus.uploading)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.nightPlumA45,
                  borderRadius: radius,
                ),
                child: const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white),
                  ),
                ),
              ),
            if (item.status == AttachmentStatus.error)
              Material(
                color: AppColors.errorInkA72,
                borderRadius: radius,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onRetry,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.refresh_rounded,
                          size: 20, color: Colors.white),
                      const SizedBox(height: 2),
                      Text(
                        'Thử lại',
                        style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      badge: Semantics(
        button: true,
        label: 'Xoá ảnh ${index + 1}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onRemove,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                        color: AppColors.blackA20,
                        blurRadius: 6,
                        offset: Offset(0, 2)),
                  ],
                ),
                child: const Icon(Icons.close_rounded,
                    size: 14, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  final VoidCallback onTap;
  const _AddTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return _Slot(
      tile: Semantics(
        button: true,
        label: 'Thêm ảnh',
        excludeSemantics: true,
        child: Material(
          color: AppColors.reviewCardBg,
          shape: RoundedRectangleBorder(borderRadius: radius),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: CustomPaint(
              painter: const _DashedBorderPainter(
                  color: AppColors.reviewAvatar, radius: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_photo_alternate_rounded,
                      size: 24, color: AppColors.violetIcon),
                  const SizedBox(height: 3),
                  Text(
                    'Thêm ảnh',
                    style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.violetLabel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Viền nét đứt bo góc (Flutter không có sẵn).
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.75),
        Radius.circular(radius),
      ));
    const dash = 5.0, gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}
