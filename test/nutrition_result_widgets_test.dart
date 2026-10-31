import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/widgets/nutrition_result/note_input_card.dart';
import 'package:snaf/widgets/nutrition_result/nutrition_totals_card.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('NoteInputCard: cham goi y them/bo vao ghi chu', (tester) async {
    final ctrl = TextEditingController();
    final focus = FocusNode();
    addTearDown(ctrl.dispose);
    addTearDown(focus.dispose);
    var submitted = 0;
    await tester.pumpWidget(_wrap(NoteInputCard(
      controller: ctrl,
      focusNode: focus,
      onSubmitted: () => submitted++,
    )));

    await tester.tap(find.text('Ít đường'));
    await tester.pump();
    expect(ctrl.text, 'Ít đường');

    await tester.tap(find.text('Thêm trứng'));
    await tester.pump();
    expect(ctrl.text, 'Ít đường, Thêm trứng');
    expect(find.text('${ctrl.text.characters.length}/200'), findsOneWidget);

    await tester.tap(find.text('Ít đường'));
    await tester.pump();
    expect(ctrl.text, 'Thêm trứng');

    await tester.showKeyboard(find.byType(TextField));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, 1);
  });

  testWidgets('NutritionTotalsCard hien tong calo va macro', (tester) async {
    await tester.pumpWidget(_wrap(const NutritionTotalsCard(
      calories: 512.4,
      fatG: 20.6,
      carbsG: 60,
      proteinG: 31.2,
    )));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('512', findRichText: true), findsOneWidget);
    expect(find.text('21g'), findsOneWidget);
    expect(find.text('60g'), findsOneWidget);
    expect(find.text('31g'), findsOneWidget);
  });
}
