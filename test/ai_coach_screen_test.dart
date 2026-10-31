import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/screens/main/ai_coach_screen.dart';

// Dùng dữ liệu demo (DemoCoachRepository) thay cho backend thật.
class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

Widget _app() => ProviderScope(
      overrides: [demoSessionProvider.overrideWith(_DemoSession.new)],
      child: const MaterialApp(home: AiCoachScreen()),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('AiCoachScreen hien header, quota va o nhap', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(tester.takeException(), isNull);

    expect(find.text('AI Coach'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+/\d+$')), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('gui tin nhan -> hien bong bong nguoi dung', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.enterText(find.byType(TextField), 'Câu hỏi thử nghiệm');
    await tester.pump();
    await tester.tap(find.byTooltip('Gửi'));
    await tester.pump();
    expect(find.text('Câu hỏi thử nghiệm'), findsOneWidget);

    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
