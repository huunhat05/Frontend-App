import 'dart:async';

/// Chạy một request bất đồng bộ sau [delay] kể từ lần [schedule] cuối cùng
/// (debounce), và bỏ qua kết quả của các lần gọi cũ hơn (stale) nếu một lần
/// [schedule] mới hơn đã xảy ra trước khi request cũ trả về.
///
/// Dùng cho màn kết quả phân tích AI: mỗi lần user sửa/xoá/thêm món hoặc đổi
/// loại bữa, gọi [schedule] lại — chỉ request cuối cùng (sau khi user dừng gõ
/// [delay]) thực sự chạy, và chỉ kết quả của request mới nhất được áp dụng.
class DebouncedRequestRunner<T> {
  DebouncedRequestRunner({this.delay = const Duration(milliseconds: 400)});

  final Duration delay;

  Timer? _timer;
  int _generation = 0;

  /// Lên lịch chạy [request] sau [delay]. Nếu [schedule] được gọi lại trước
  /// khi timer bắn, lần lên lịch trước đó bị huỷ (không chạy, không gọi
  /// callback nào của nó).
  ///
  /// [onResult] chỉ được gọi nếu đây vẫn là lần [schedule] mới nhất tại thời
  /// điểm [request] hoàn tất (không có lần [schedule] nào mới hơn xen vào).
  /// [onError] cũng chỉ gọi khi không bị stale, tương tự.
  void schedule({
    required Future<T> Function() request,
    required void Function(T result) onResult,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) {
    _timer?.cancel();
    final generation = ++_generation;
    _timer = Timer(delay, () async {
      try {
        final result = await request();
        if (generation == _generation) onResult(result);
      } catch (e, st) {
        if (generation == _generation) onError?.call(e, st);
      }
    });
  }

  /// Huỷ lần lên lịch đang chờ (nếu có) mà không chạy request.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    // Vô hiệu hoá kết quả của bất kỳ request nào đang bay tới.
    _generation++;
  }

  void dispose() => cancel();
}
