import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/utils/debounced_request_runner.dart';

void main() {
  group('DebouncedRequestRunner', () {
    test('only runs the request once after rapid re-scheduling (debounce)', () async {
      final runner = DebouncedRequestRunner<int>(delay: const Duration(milliseconds: 30));
      var callCount = 0;
      int? lastResult;

      Future<int> req() async {
        callCount++;
        return callCount;
      }

      // Giả lập user sửa 3 lần liên tiếp: chỉ lần schedule cuối còn sống sau cửa sổ debounce.
      runner.schedule(request: req, onResult: (r) => lastResult = r);
      await Future.delayed(const Duration(milliseconds: 10));
      runner.schedule(request: req, onResult: (r) => lastResult = r);
      await Future.delayed(const Duration(milliseconds: 10));
      runner.schedule(request: req, onResult: (r) => lastResult = r);

      // Chưa chạy: vẫn trong cửa sổ debounce tính từ lần gọi cuối.
      expect(callCount, 0);

      await Future.delayed(const Duration(milliseconds: 60));

      expect(callCount, 1);
      expect(lastResult, 1);
      runner.dispose();
    });

    test('ignores a stale (older) response that resolves after a newer schedule', () async {
      final runner = DebouncedRequestRunner<String>(delay: const Duration(milliseconds: 10));
      final results = <String>[];

      // Request đầu chậm (resolve sau request thứ hai).
      runner.schedule(
        request: () async {
          await Future.delayed(const Duration(milliseconds: 80));
          return 'stale';
        },
        onResult: results.add,
      );

      await Future.delayed(const Duration(milliseconds: 40));

      // Lần schedule thứ hai chạy request nhanh: phải thắng dù request đầu vẫn đang chạy và resolve muộn hơn.
      runner.schedule(
        request: () async {
          await Future.delayed(const Duration(milliseconds: 10));
          return 'fresh';
        },
        onResult: results.add,
      );

      await Future.delayed(const Duration(milliseconds: 120));

      expect(results, ['fresh']);
      runner.dispose();
    });

    test('cancel() prevents a pending schedule from ever running', () async {
      final runner = DebouncedRequestRunner<int>(delay: const Duration(milliseconds: 20));
      var ran = false;

      runner.schedule(
        request: () async => 1,
        onResult: (_) => ran = true,
      );
      runner.cancel();

      await Future.delayed(const Duration(milliseconds: 60));

      expect(ran, isFalse);
    });

    test('onError is invoked for a non-stale failing request', () async {
      final runner = DebouncedRequestRunner<int>(delay: const Duration(milliseconds: 10));
      Object? capturedError;

      runner.schedule(
        request: () async => throw StateError('boom'),
        onResult: (_) {},
        onError: (e, st) => capturedError = e,
      );

      await Future.delayed(const Duration(milliseconds: 60));

      expect(capturedError, isA<StateError>());
      runner.dispose();
    });
  });
}
