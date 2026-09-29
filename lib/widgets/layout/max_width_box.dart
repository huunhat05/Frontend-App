import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Căn giữa [child] và giới hạn chiều rộng tối đa [maxWidth].
///
/// Khi màn hình hẹp hơn [maxWidth] (mobile) child nhận đúng constraint gốc
/// (rộng = cha, cao = cha nếu có giới hạn) nên UI mobile không đổi.
class MaxWidthBox extends StatelessWidget {
  final double maxWidth;
  final Widget child;
  final AlignmentGeometry alignment;

  const MaxWidthBox({
    super.key,
    required this.child,
    this.maxWidth = 720,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final width =
            c.hasBoundedWidth ? math.min(c.maxWidth, maxWidth) : maxWidth;
        return Align(
          alignment: alignment,
          child: SizedBox(
            width: width,
            height: c.hasBoundedHeight ? c.maxHeight : null,
            child: child,
          ),
        );
      },
    );
  }
}
