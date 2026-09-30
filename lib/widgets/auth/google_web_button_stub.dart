import 'package:flutter/widgets.dart';

/// Mobile/desktop: không có nút Google render sẵn (chỉ web dùng).
Widget buildGoogleRenderedButton(double width) => const SizedBox.shrink();
