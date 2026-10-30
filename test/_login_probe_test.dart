import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/screens/auth/login_screen.dart';

void main() {
  final sizes = <String, Size>{
    'iPhoneSE': const Size(375, 667),
    'Pixel4a': const Size(393, 851),
    'small': const Size(360, 640),
  };

  for (final entry in sizes.entries) {
    testWidgets('login screen fits without overflow on ${entry.key}',
        (tester) async {
      await tester.binding.setSurfaceSize(entry.value);
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;

      final originalOnError = FlutterError.onError;
      addTearDown(() async {
        FlutterError.onError = originalOnError;
        await tester.binding.setSurfaceSize(null);
        tester.view.reset();
      });
      FlutterError.onError = (details) {
        // ignore: avoid_print
        print('${entry.key}: FULL_ERROR: ${details.exceptionAsString()}');
        // ignore: avoid_print
        print('${entry.key}: CONTEXT: ${details.context}');
        // ignore: avoid_print
        print('${entry.key}: LIBRARY: ${details.library}');
        // ignore: avoid_print
        print('${entry.key}: SUMMARY: ${details.summary}');
        originalOnError?.call(details);
      };

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final exception = tester.takeException();
      if (exception != null) {
        // ignore: avoid_print
        print('${entry.key}: EXCEPTION TYPE=${exception.runtimeType}');
        if (exception is FlutterError) {
          for (final info in exception.diagnostics) {
            // ignore: avoid_print
            print('${entry.key}: DIAG: ${info.toStringDeep()}');
          }
        } else {
          // ignore: avoid_print
          print('${entry.key}: MESSAGE=${exception.toString()}');
        }
      } else {
        // ignore: avoid_print
        print('${entry.key}: no exception');
      }

      // Measure scrollable extent
      final scrollableFinder = find.byType(Scrollable);
      if (scrollableFinder.evaluate().isNotEmpty) {
        final state = tester.state(scrollableFinder.first) as ScrollableState;
        final pos = state.position;
        // ignore: avoid_print
        print(
            '${entry.key}: minScrollExtent=${pos.minScrollExtent} maxScrollExtent=${pos.maxScrollExtent} viewportDim=${pos.viewportDimension}');
      }

      final dividerText = find.text('Hoặc đăng nhập với');
      if (dividerText.evaluate().isNotEmpty) {
        // ignore: avoid_print
        print('${entry.key}: dividerTextSize=${tester.getSize(dividerText)}');
      }
      final socialRowFinder = find.byWidgetPredicate(
        (w) => w is Row && w.mainAxisSize == MainAxisSize.min,
      );
      // ignore: avoid_print
      print('${entry.key}: min-Row count=${socialRowFinder.evaluate().length}');

      expect(exception, isNull, reason: 'Login must fit ${entry.key} without layout errors');
    });
  }
}
