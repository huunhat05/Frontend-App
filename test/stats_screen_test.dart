import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/screens/main/stats_screen.dart';

// Dùng dữ liệu demo (DemoNutritionRepository) thay cho backend thật.
class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

void main() {
  testWidgets('StatsScreen renders without layout exceptions', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [demoSessionProvider.overrideWith(_DemoSession.new)],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );

    // Pump once — shows loading indicator (before demo 250ms delay resolves)
    expect(tester.takeException(), isNull);

    // Resolve the 250ms demo delay + any post-frame microtasks
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    // Verify key UI elements are present
    expect(find.text('Bữa sáng'), findsOneWidget);
    expect(find.text('Bữa trưa'), findsOneWidget);
    expect(find.text('Xem đề xuất'), findsOneWidget);
    expect(find.text('Ngày'), findsOneWidget);
    expect(find.text('Tháng'), findsOneWidget);
  });
}
