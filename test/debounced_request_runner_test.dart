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

      // Simulate the user editing 3 times quickly — only the last schedule
      // should survive past the debounce window.
      runner.schedule(request: req, onResult: (r) => lastResult = r);
      await Future.delayed(const Duration(milliseconds: 10));
      runner.schedule(request: req, onResult: (r) => lastResult = r);
      await Future.delayed(const Duration(milliseconds: 10));
      runner.schedule(request: req, onResult: (r) => lastResult = r);

      // Not yet fired — well within the debounce window since the last call.
      expect(callCount, 0);

      await Future.delayed(const Duration(milliseconds: 60));

      expect(callCount, 1);
      expect(lastResult, 1);
      runner.dispose();
    });

    test('ignores a stale (older) response that resolves after a newer schedule', () async {
      final runner = DebouncedRequestRunner<String>(delay: const Duration(milliseconds: 10));
      final results = <String>[];

      // First request is slow (resolves after the second one).
      runner.schedule(
        request: () async {
          await Future.delayed(const Duration(milliseconds: 80));
          return 'stale';
        },
        onResult: results.add,
      );

      await Future.delayed(const Duration(milliseconds: 40));

      // Second schedule fires a fast request — should win even though the
      // first one is still in flight and resolves later.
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
