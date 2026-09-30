import 'package:flutter/widgets.dart';

/// Trên web, `XFile.path` là blob URL nên dùng Image.network.
Widget pickedImage(
  String path, {
  BoxFit? fit,
  ImageErrorWidgetBuilder? errorBuilder,
}) =>
    Image.network(path, fit: fit, errorBuilder: errorBuilder);
