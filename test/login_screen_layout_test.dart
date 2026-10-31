import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/screens/auth/login_screen.dart';

// Hồi quy overflow của _OrDivider ("Hoặc đăng nhập với") trên màn hình nhỏ.
void main() {
  const sizes = <String, Size>{
    'iPhoneSE': Size(375, 667),
    'Pixel4a': Size(393, 851),
    'small': Size(360, 640),
  };

  for (final entry in sizes.entries) {
    testWidgets('man login khong overflow tren ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Hoặc đăng nhập với'), findsOneWidget);
    });
  }
}
