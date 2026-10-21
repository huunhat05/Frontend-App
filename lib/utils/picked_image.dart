import 'dart:io';

import 'package:flutter/widgets.dart';

/// Hiển thị ảnh từ [path] (đường dẫn file trên thiết bị).
Widget pickedImage(
  String path, {
  BoxFit? fit,
  ImageErrorWidgetBuilder? errorBuilder,
}) =>
    Image.file(File(path), fit: fit, errorBuilder: errorBuilder);
