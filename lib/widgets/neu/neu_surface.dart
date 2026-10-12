import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../theme/neu_tokens.dart';

/// Tắt cache ảnh bóng trên web: --dart-define=SNAF_NEU_RASTER_CACHE=false.
const bool _kNeuRasterCache =
    bool.fromEnvironment('SNAF_NEU_RASTER_CACHE', defaultValue: true);

/// Vẽ khối neumorphism: MỘT màu nền phẳng + 2 bóng đối xứng cùng-sắc-nền.
///
/// raised (t=0): bóng sáng trên-trái + bóng tối dưới-phải nằm NGOÀI khối.
/// inset/pressed (t=1): 2 bóng đó đổi chỗ và nằm TRONG khối (carve-in).
/// `t` nội suy mượt giữa 2 trạng thái (dùng cho NeuButton khi nhấn).
class NeuSurfacePainter extends CustomPainter {
  final NeuSurfaceStyle style;
  final double radius;
  final double depth;
  final Animation<double>? press;
  final bool inset;
  final bool elevated;

  /// Khối PHẲNG: chỉ màu nền + viền mảnh cùng sắc, không bóng. Dùng cho phần
  /// thông tin để trang không chói vì quá nhiều quầng sáng; [inset] vẫn thắng
  /// (chip phẳng khi nhấn vẫn lõm xuống).
  final bool flat;

  NeuSurfacePainter({
    required this.style,
    required this.radius,
    this.depth = NeuDepth.l,
    this.press,
    this.inset = false,
    this.elevated = true,
    this.flat = false,
  }) : super(repaint: press);

  static double _sigma(double blur) => Shadow.convertRadiusToSigma(blur);

  static Paint _blurPaint(Color c, double blur) => Paint()
    ..color = c
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, _sigma(blur));

  static Color _a(Color c, double k) =>
      c.withValues(alpha: (c.a * k).clamp(0.0, 1.0));

  /// Bóng nằm TRONG khối: path = rect lớn − RRect lệch [offset], blur mềm.
  /// Gọi SAU canvas.clipRRect(rrect).
  static void paintInset(
    Canvas canvas,
    RRect rrect,
    Color color,
    Offset offset,
    double blur,
  ) {
    if (color.a <= 0) return;
    final pad = blur * 2 + offset.distance + 4;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rrect.outerRect.inflate(pad))
      ..addRRect(rrect.shift(offset));
    canvas.drawPath(path, _blurPaint(color, blur));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = inset ? 1.0 : (press?.value ?? 0.0).clamp(0.0, 1.0);
    if (flat && t == 0) {
      _paintFlat(canvas, size);
      return;
    }
    // Web không có raster cache: mỗi khung hình khi cuộn đều vẽ lại toàn bộ
    // bóng blur (2 MaskFilter/khối) → giật. Khối đứng yên (không đang nhấn)
    // được vẽ sẵn thành ảnh 1 lần rồi chỉ drawImage — rẻ hơn nhiều.
    if (kIsWeb &&
        _kNeuRasterCache &&
        (t == 0 || t == 1) &&
        _paintCached(canvas, size, t)) {
      return;
    }
    _paintSurface(canvas, size, t);
  }

  /// Lề ảnh cache để chứa bóng ngoài (blur tràn ra ngoài khối).
  double get _pad => depth * 2.4 * 2 + depth + 2;

  bool _paintCached(Canvas canvas, Size size, double t) {
    if (size.isEmpty) return false;
    final dpr =
        ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1.0;
    final pad = _pad;
    final pixels =
        (size.width + pad * 2) * (size.height + pad * 2) * dpr * dpr;
    // Khối rất lớn (card cả màn) tốn bộ nhớ GPU → vẽ trực tiếp như cũ.
    if (pixels > _NeuRasterCache.maxImagePixels) return false;
    final key = _NeuRasterKey(style.base, style.light, style.dark, radius,
        depth, elevated, t, size, dpr);
    final image = _NeuRasterCache.lookup(key) ?? _NeuRasterCache.store(
      key,
      _rasterize(size, t, pad, dpr),
    );
    final dst = Rect.fromLTWH(
      -pad,
      -pad,
      image.width / dpr,
      image.height / dpr,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.low,
    );
    return true;
  }

  ui.Image _rasterize(Size size, double t, double pad, double dpr) {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    c.scale(dpr);
    c.translate(pad, pad);
    _paintSurface(c, size, t);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      ((size.width + pad * 2) * dpr).ceil(),
      ((size.height + pad * 2) * dpr).ceil(),
    );
    picture.dispose();
    return image;
  }

  void _paintFlat(Canvas canvas, Size size) {
    final r = radius.clamp(0.0, size.shortestSide / 2);
    final rrect =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r));
    canvas.drawRRect(rrect, Paint()..color = style.base);
    canvas.drawRRect(
      rrect.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.lerp(style.base, style.dark, .38)!,
    );
  }

  void _paintSurface(Canvas canvas, Size size, double t) {
    final rect = Offset.zero & size;
    final r = radius.clamp(0.0, size.shortestSide / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(r));
    final d = depth;
    final blur = d * 2.4;

    // ── Bóng NGOÀI (raised) — mờ dần khi t → 1 ─────────────────────────
    if (elevated && t < 1) {
      final k = 1 - t;
      canvas.drawRRect(
        rrect.shift(Offset(-d, -d)),
        _blurPaint(_a(style.light, k), blur),
      );
      canvas.drawRRect(
        rrect.shift(Offset(d, d)),
        _blurPaint(_a(style.dark, k), blur),
      );
    }

    // ── Thân: MÀU PHẲNG duy nhất (monochrome) ───────────────────────────
    canvas.drawRRect(rrect, Paint()..color = style.base);

    // ── Bóng TRONG (inset/pressed) — hiện dần khi t → 1, vị trí ĐẢO chỗ:
    // tối ở trên-trái (carve-in), sáng ở dưới-phải. ──────────────────────
    if (t > 0) {
      canvas.save();
      canvas.clipRRect(rrect);
      paintInset(canvas, rrect, _a(style.dark, t), Offset(d, d), blur * .7);
      paintInset(
          canvas, rrect, _a(style.light, t), Offset(-d, -d), blur * .7);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(NeuSurfacePainter old) =>
      !identical(old.style, style) ||
      old.radius != radius ||
      old.depth != depth ||
      old.press != press ||
      old.inset != inset ||
      old.elevated != elevated ||
      old.flat != flat;
}

/// Key ảnh cache: mọi thứ ảnh hưởng tới hình vẽ của khối.
@immutable
class _NeuRasterKey {
  final Color base, light, dark;
  final double radius, depth, t, dpr;
  final bool elevated;
  final Size size;

  const _NeuRasterKey(this.base, this.light, this.dark, this.radius,
      this.depth, this.elevated, this.t, this.size, this.dpr);

  @override
  bool operator ==(Object other) =>
      other is _NeuRasterKey &&
      other.base == base &&
      other.light == light &&
      other.dark == dark &&
      other.radius == radius &&
      other.depth == depth &&
      other.elevated == elevated &&
      other.t == t &&
      other.size == size &&
      other.dpr == dpr;

  @override
  int get hashCode =>
      Object.hash(base, light, dark, radius, depth, elevated, t, size, dpr);
}

/// LRU theo tổng số pixel, dùng chung: các khối giống nhau (chip ngày,
/// pill...) chung 1 ảnh. Ảnh bị loại không dispose thủ công — có thể vẫn đang
/// được một frame đã ghi tham chiếu; để GC thu hồi.
abstract final class _NeuRasterCache {
  /// ~2.5M px ≈ 10MB/ảnh; tổng ~16M px ≈ 64MB bộ nhớ GPU.
  static const maxImagePixels = 2500000.0;
  static const _maxTotalPixels = 16000000;
  static final Map<_NeuRasterKey, ui.Image> _map = {};
  static int _totalPixels = 0;

  static ui.Image? lookup(_NeuRasterKey key) {
    final image = _map.remove(key);
    if (image != null) _map[key] = image; // đưa lên cuối = mới dùng
    return image;
  }

  static ui.Image store(_NeuRasterKey key, ui.Image image) {
    _map[key] = image;
    _totalPixels += image.width * image.height;
    while (_totalPixels > _maxTotalPixels && _map.length > 1) {
      final oldest = _map.keys.first;
      final evicted = _map.remove(oldest)!;
      _totalPixels -= evicted.width * evicted.height;
    }
    return image;
  }
}

/// Khối neumorphism tái dùng (nút, card, icon box, vỏ input).
///
/// Bóng tràn nhẹ ra ngoài widget khi raised (≈ depth px mỗi phía); parent
/// không nên clip sát mép.
class NeuSurface extends StatefulWidget {
  final Widget? child;
  final NeuTone tone;
  final double radius;
  final double depth;
  final NeuSurfaceStyle? style;
  final Animation<double>? press;
  final bool inset;
  final bool elevated;
  final bool flat;
  final double? width;
  final double? height;

  const NeuSurface({
    super.key,
    this.child,
    required this.tone,
    required this.radius,
    this.depth = NeuDepth.l,
    this.style,
    this.press,
    this.inset = false,
    this.elevated = true,
    this.flat = false,
    this.width,
    this.height,
  });

  @override
  State<NeuSurface> createState() => _NeuSurfaceState();
}

class _NeuSurfaceState extends State<NeuSurface> {
  late NeuSurfaceStyle _style = _resolve();

  NeuSurfaceStyle _resolve() =>
      widget.style ?? NeuSurfaceStyle.fromTone(widget.tone);

  @override
  void didUpdateWidget(NeuSurface old) {
    super.didUpdateWidget(old);
    if (old.style != widget.style || old.tone != widget.tone) {
      _style = _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: NeuSurfacePainter(
          style: _style,
          radius: widget.radius,
          depth: widget.depth,
          press: widget.press,
          inset: widget.inset,
          elevated: widget.elevated,
          flat: widget.flat,
        ),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: widget.child,
        ),
      ),
    );
  }
}
