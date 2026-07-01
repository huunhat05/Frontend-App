import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/screens/main/stats_screen.dart';

void main() {
  testWidgets('StatsScreen renders without layout exceptions', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: StatsScreen()),
      ),
    );

    // Pump once — shows loading indicator (before mock 60ms delay resolves)
    expect(tester.takeException(), isNull);

    // Resolve the 60ms mock delay + any post-frame microtasks
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    // Verify key UI elements are present
    expect(find.text('Bữa sáng'), findsOneWidget);
    expect(find.text('Bữa trưa'), findsOneWidget);
    expect(find.text('Xem đề xuất'), findsOneWidget);
    expect(find.text('Ngày'), findsOneWidget);
    expect(find.text('Tháng'), findsOneWidget);
  });
}
