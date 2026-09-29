import 'dart:io';

import 'package:flutter/widgets.dart';

/// Hiển thị ảnh từ [path] (đường dẫn file trên mobile/desktop).
Widget pickedImage(
  String path, {
  BoxFit? fit,
  ImageErrorWidgetBuilder? errorBuilder,
}) =>
    Image.file(File(path), fit: fit, errorBuilder: errorBuilder);
