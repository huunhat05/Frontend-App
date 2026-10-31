import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/widgets/nutrition/suggestions/suggestions_meal_picker.dart';
import 'package:snaf/widgets/nutrition/suggestions/suggestions_states.dart';
import 'package:snaf/widgets/nutrition/suggestions_sheet.dart';

// Dùng dữ liệu demo thay cho backend thật.
class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

class _FakeAuth extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

void main() {
  testWidgets('SuggestionsSheet shows header, skeleton, then demo result',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        demoSessionProvider.overrideWith(_DemoSession.new),
        authNotifierProvider.overrideWith(_FakeAuth.new),
      ],
      child: MaterialApp(
        home: Scaffold(body: SuggestionsSheet(date: DateTime.now())),
      ),
    ));

    expect(find.text('Gợi ý món còn thiếu'), findsOneWidget);
    expect(find.byType(SuggestionsLoadingSkeleton), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    expect(find.byType(SuggestionsLoadingSkeleton), findsNothing);
    expect(find.text('Bữa sáng'), findsOneWidget);
    expect(find.text('Bữa tối'), findsOneWidget);
    expect(find.text('CÒN THIẾU TRONG NGÀY'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('SuggestionsMealPicker reports selection', (tester) async {
    MealType? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SuggestionsMealPicker(
          selected: MealType.breakfast,
          logged: const {MealType.lunch},
          onSelect: (t) => picked = t,
        ),
      ),
    ));
    await tester.tap(find.text('Bữa tối'));
    expect(picked, MealType.dinner);
  });

  testWidgets('SuggestionsMessageBlock shows message and action',
      (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SuggestionsMessageBlock(
          icon: Icons.cloud_off_rounded,
          message: 'Không có gợi ý',
          actionLabel: 'Thử lại',
          onAction: () => tapped++,
        ),
      ),
    ));
    expect(find.text('Không có gợi ý'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(tapped, 1);
  });
}
