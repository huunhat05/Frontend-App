import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/widgets/stats/month_calendar.dart';
import 'package:snaf/widgets/stats/month_overview.dart';
import 'package:snaf/widgets/stats/month_summary.dart';

// Dùng dữ liệu demo (DemoNutritionRepository) thay cho backend thật.
class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

class _FakeAuth extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

void main() {
  testWidgets('MonthOverview shows nav, legend, then summary', (tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    var shifted = 0;
    DateTime? picked;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        demoSessionProvider.overrideWith(_DemoSession.new),
        authNotifierProvider.overrideWith(_FakeAuth.new),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonthOverview(
              month: now,
              selectedDate: now,
              onMonthChanged: (_) => shifted++,
              onDaySelected: (d) => picked = d,
              onLockedTap: () {},
            ),
          ),
        ),
      ),
    ));

    expect(find.text('Tháng ${now.month}, ${now.year}'), findsOneWidget);
    expect(find.byType(MonthSummarySkeleton), findsOneWidget);
    expect(find.byType(MonthLegend), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.byType(MonthSummarySkeleton), findsNothing);
    expect(find.byType(MonthSummaryCard), findsOneWidget);
    expect(find.byType(MonthDayCell), findsWidgets);

    await tester.tap(find.byTooltip('Tháng trước'));
    expect(shifted, 1);

    await tester.tap(find.descendant(
      of: find.byType(MonthDayCell),
      matching: find.text('${now.day}'),
    ));
    await tester.pump();
    expect(picked, isNotNull);
  });

  testWidgets('MonthMessageCard shows message and retry', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MonthMessageCard(
          icon: Icons.cloud_off_rounded,
          message: 'Không tải được',
          actionLabel: 'Thử lại',
          onAction: () => tapped++,
        ),
      ),
    ));
    expect(find.text('Không tải được'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(tapped, 1);
  });
}
