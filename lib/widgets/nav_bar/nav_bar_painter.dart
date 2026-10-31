import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

// ─── CustomPainter thanh nav (neumorphism) ───
// Thanh pill (rounded-rect) với chỗ khuyết cubic-bezier mượt tuỳ chọn tại
// `notchCenterX`. Nền là MỘT màu phẳng (không gradient nhiều màu) — thanh
// "nổi" khỏi trang chỉ nhờ 2 bóng đối xứng cùng sắc: sáng trên-trái, tối
// dưới-phải.

class NavBarPainter extends CustomPainter {
  final double notchCenterX;
  final bool showNotch;

  static const double _notchW = 60.0; // tổng bề rộng miệng chỗ khuyết
  static const double _notchD = 24.0; // độ sâu chỗ khuyết tính từ đỉnh thanh
  static const double _radius = 20.0; // bo góc rounded-rect (không phải pill tròn hẳn)

  /// Biên độ bóng (không còn là lớp đáy chiếm layout — chỉ là khoảng chừa
  /// cho bóng đổ tràn ra ngoài widget).
  static const double depth = 6.0;

  /// Nền phẳng — cùng tông với [NeuTones.mainWhite] để thanh nav "nổi" lên
  /// từ chính mặt phẳng nền, không lệch màu.
  static const _base = AppColors.neuBase;
  static const _light = AppColors.background;
  static const _dark = AppColors.navShadowDark;

  const NavBarPainter({required this.notchCenterX, required this.showNotch});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = _buildPath(w, h);

    // (1) Bóng sáng trên-trái + bóng tối dưới-phải — cùng sắc nền, mềm.
    canvas.drawPath(
      path.shift(const Offset(-depth, -depth)),
      Paint()
        ..color = _light.withValues(alpha: .8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      path.shift(const Offset(depth, depth)),
      Paint()
        ..color = _dark.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // (2) Thân phẳng — MÀU DUY NHẤT.
    canvas.drawPath(path, Paint()..color = _base);
  }

  Path _buildPath(double w, double h) {
    const r = _radius;

    if (!showNotch) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(0, 0, w, h), const Radius.circular(r)),
        );
    }

    const shoulder = 14.0; // độ blend ngang ở mỗi bên chỗ khuyết

    // Giữ cả chỗ khuyết (kể cả phần blend) nằm trong thanh để không bao giờ
    // tràn qua góc bo — nguyên nhân gốc của lỗi viền cũ.
    final nc = notchCenterX.clamp(_notchW / 2 + r, w - _notchW / 2 - r);
    final nL = nc - _notchW / 2;
    final nR = nc + _notchW / 2;

    // Điểm cạnh phẳng chuyển sang phần blend của chỗ khuyết — kẹp trong cạnh thẳng.
    final leftBlend = (nL - shoulder).clamp(r, w - r);
    final rightBlend = (nR + shoulder).clamp(r, w - r);

    // góc trên-trái → cạnh trên phẳng → chỗ khuyết → cạnh trên phẳng → góc trên-phải
    // → cạnh phải → đáy → cạnh trái → đóng path.
    return Path()
      ..moveTo(r, 0)
      ..lineTo(leftBlend, 0)
      // vai trái (cubic bezier — hạ dần vào chỗ khuyết)
      ..cubicTo(nL + shoulder * 0.5, 0, nL + shoulder * 0.5, _notchD,
          nc - _notchW * 0.18, _notchD)
      // đáy chỗ khuyết (hơi cong chữ S cho mềm)
      ..cubicTo(nc - 6, _notchD, nc + 6, _notchD, nc + _notchW * 0.18, _notchD)
      // vai phải (nâng dần lên cạnh trên phẳng)
      ..cubicTo(nR - shoulder * 0.5, _notchD, nR - shoulder * 0.5, 0, rightBlend, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldRepaint(covariant NavBarPainter old) =>
      old.notchCenterX != notchCenterX || old.showNotch != showNotch;
}
