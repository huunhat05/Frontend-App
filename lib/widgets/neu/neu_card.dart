import 'package:flutter/material.dart';

import '../../theme/neu_tokens.dart';
import 'neu_surface.dart';

/// Card neumorphism: khối phẳng cùng màu nền, raised nhờ 2 bóng đối xứng.
class NeuCard extends StatelessWidget {
  final Widget child;
  final NeuTone tone;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final double? width;

  const NeuCard({
    super.key,
    required this.child,
    this.tone = NeuTones.mainWhite,
    this.radius = NeuRadius.card,
    this.depth = NeuDepth.l,
    this.padding = const EdgeInsets.all(20),
    this.width,
  });

  /// List item (Messages/Profile): r24 d5 padding (16,14).
  const NeuCard.listItem({
    super.key,
    required this.child,
    this.tone = NeuTones.mainWhite,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.width,
  })  : radius = NeuRadius.listItem,
        depth = 5;

  @override
  Widget build(BuildContext context) {
    return NeuSurface(
      tone: tone,
      radius: radius,
      depth: depth,
      width: width,
      child: Padding(padding: padding, child: child),
    );
  }
}
