import 'package:flutter/material.dart';

import 'camera_style.dart';

// ─── CustomPainter: 4 góc khung chữ L bo tròn với gradient pastel ────────────

class CameraCornerBracketOverlay extends StatelessWidget {
  const CameraCornerBracketOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: CameraCornerBracketPainter(),
      size: Size.infinite,
    );
  }
}

class CameraCornerBracketPainter extends CustomPainter {
  static const double _armLength = 28.0; // chiều dài mỗi cạnh L
  static const double _radius    = 12.0; // bán kính bo góc
  static const double _stroke    = 4.0;  // độ dày nét
  static const double _margin    = 20.0; // lề cách mép container

  @override
  void paint(Canvas canvas, Size size) {
    // Định nghĩa 4 góc với hướng vẽ
    final corners = [
      const CameraCornerSpec(
        origin: Offset(_margin, _margin),
        hDir: 1.0,  // sang phải
        vDir: 1.0,  // xuống
      ),
      CameraCornerSpec(
        origin: Offset(size.width - _margin, _margin),
        hDir: -1.0, // sang trái
        vDir: 1.0,  // xuống
      ),
      CameraCornerSpec(
        origin: Offset(_margin, size.height - _margin),
        hDir: 1.0,  // sang phải
        vDir: -1.0, // lên
      ),
      CameraCornerSpec(
        origin: Offset(size.width - _margin, size.height - _margin),
        hDir: -1.0, // sang trái
        vDir: -1.0, // lên
      ),
    ];

    for (final corner in corners) {
      _drawCorner(canvas, size, corner);
    }
  }

  void _drawCorner(Canvas canvas, Size size, CameraCornerSpec c) {
    final path = Path();

    final hDir = c.hDir;
    final vDir = c.vDir;
    final o    = c.origin;

    // Đầu ngoài cánh tay ngang
    final hEnd = Offset(o.dx + hDir * _armLength, o.dy);
    // Đầu ngoài cánh tay dọc
    final vEnd = Offset(o.dx, o.dy + vDir * _armLength);

    // Điểm tiếp tuyến trên cạnh ngang (cách gốc góc _radius về phía ngoài)
    final hTan = Offset(o.dx + hDir * _radius, o.dy);
    // Điểm tiếp tuyến trên cạnh dọc
    final vTan = Offset(o.dx, o.dy + vDir * _radius);

    // Vẽ: hEnd → hTan → (bo góc qua gốc) → vTan → vEnd
    path.moveTo(hEnd.dx, hEnd.dy);
    path.lineTo(hTan.dx, hTan.dy);
    // quadraticBezierTo: điểm điều khiển = gốc góc thực (origin), đích = vTan
    path.quadraticBezierTo(o.dx, o.dy, vTan.dx, vTan.dy);
    path.lineTo(vEnd.dx, vEnd.dy);

    // Shader gradient trải trên toàn kích thước overlay
    final shaderRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..style       = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap   = StrokeCap.round
      ..shader      = CameraStyle.pastelGradient.createShader(shaderRect);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─── Dữ liệu mô tả 1 góc bracket ────────────────────────────────────────────

class CameraCornerSpec {
  final Offset origin; // điểm góc ngoài cùng
  final double hDir;   // +1 = phải, -1 = trái
  final double vDir;   // +1 = xuống, -1 = lên

  const CameraCornerSpec({
    required this.origin,
    required this.hDir,
    required this.vDir,
  });
}
