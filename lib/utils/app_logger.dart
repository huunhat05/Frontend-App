import 'package:flutter/foundation.dart';

/// Nơi nhận log lỗi/cảnh báo. Mặc định in ra console; sau này thay bằng
/// endpoint backend / Crashlytics qua [AppLogger.sink].
typedef AppLogSink = void Function(
  String level,
  Object message,
  StackTrace? stack,
  String? context,
);

/// Logger tối giản cho toàn app (cố ý không dùng Sentry).
class AppLogger {
  AppLogger._();

  /// Có thể gán lại để đẩy log lên dịch vụ ngoài.
  static AppLogSink sink = _debugPrintSink;

  static void error(Object error, StackTrace? stack, {String? context}) =>
      sink('error', error, stack, context);

  static void warn(Object message, {String? context}) =>
      sink('warn', message, null, context);

  static void _debugPrintSink(
    String level,
    Object message,
    StackTrace? stack,
    String? context,
  ) {
    final tag = context == null ? '' : ' [$context]';
    debugPrint('[$level]$tag $message');
    if (stack != null) debugPrint(stack.toString());
  }
}
