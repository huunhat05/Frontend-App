import 'package:flutter/material.dart';

import '../../theme/neu_tokens.dart';
import 'neu_surface.dart';

/// Card. Mặc định PHẲNG (nền + viền mảnh) — phần lớn card chỉ chứa thông tin,
/// nếu cái nào cũng nổi bóng 2 chiều thì cả trang chói và không còn điểm nhấn.
/// Truyền [raised] cho card QUAN TRỌNG NHẤT của trang (tối đa 1–2 cái) hoặc
/// card nổi trên lớp phủ (dialog).
class NeuCard extends StatelessWidget {
  final Widget child;
  final NeuTone tone;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final double? width;
  final bool raised;

  const NeuCard({
    super.key,
    required this.child,
    this.tone = NeuTones.mainWhite,
    this.radius = NeuRadius.card,
    this.depth = NeuDepth.l,
    this.padding = const EdgeInsets.all(20),
    this.width,
    this.raised = false,
  });

  /// Item danh sách (Messages/Profile): r24 d5 padding (16,14).
  const NeuCard.listItem({
    super.key,
    required this.child,
    this.tone = NeuTones.mainWhite,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.width,
    this.raised = false,
  })  : radius = NeuRadius.listItem,
        depth = 5;

  @override
  Widget build(BuildContext context) {
    return NeuSurface(
      tone: tone,
      radius: radius,
      depth: depth,
      width: width,
      flat: !raised,
      child: Padding(padding: padding, child: child),
    );
  }
}
