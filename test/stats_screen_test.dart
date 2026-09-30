import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/screens/main/stats_screen.dart';

// Dùng dữ liệu demo (DemoNutritionRepository) thay cho backend thật.
class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

Widget _app() => ProviderScope(
      overrides: [demoSessionProvider.overrideWith(_DemoSession.new)],
      child: const MaterialApp(home: StatsScreen()),
    );

String _dm(DateTime d) => DateFormat('dd/MM').format(d);

void main() {
  testWidgets('StatsScreen renders without layout exceptions', (tester) async {
    await tester.pumpWidget(_app());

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

    // Chờ các request tải trước ngày liền kề kết thúc.
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('đổi ngày: header đổi ngay, vuốt sang tuần trước',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    final today = DateTime.now();
    expect(find.textContaining(_dm(today)), findsOneWidget);

    // Bấm chip ngày khác trong tuần → header đổi ngay, không chờ dữ liệu.
    final other = today.weekday == 1
        ? DateTime(today.year, today.month, today.day + 1)
        : DateTime(today.year, today.month, today.day - 1);
    await tester.tap(find.text('${other.day}').first);
    await tester.pump();
    expect(find.textContaining(_dm(other)), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Vuốt phải trên hàng ngày → lùi 1 tuần.
    await tester.fling(find.text('${other.day}').first, const Offset(300, 0), 800);
    await tester.pump();
    final lastWeek = DateTime(other.year, other.month, other.day - 7);
    expect(find.textContaining(_dm(lastWeek)), findsOneWidget);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
