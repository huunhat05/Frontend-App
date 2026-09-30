import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/screens/main/stats_screen.dart';
import 'package:snaf/utils/responsive.dart';
import 'package:snaf/widgets/layout/auth_frame.dart';
import 'package:snaf/widgets/nav_bar/side_nav_bar.dart';

class _DemoSession extends DemoSessionNotifier {
  @override
  bool build() => true;
}

void main() {
  test('Breakpoints classify widths', () {
    expect(Breakpoints.of(599), ScreenSize.mobile);
    expect(Breakpoints.of(600), ScreenSize.tablet);
    expect(Breakpoints.of(1023), ScreenSize.tablet);
    expect(Breakpoints.of(1024), ScreenSize.desktop);
  });

  testWidgets('StatsScreen 2-column layout has no exceptions at 1200px',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [demoSessionProvider.overrideWith(_DemoSession.new)],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Bữa sáng'), findsOneWidget);
    // Chờ các request tải trước ngày liền kề kết thúc.
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('SideNavBar renders extended and compact', (tester) async {
    for (final extended in [true, false]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Row(children: [
                SideNavBar(
                    currentIndex: 0, extended: extended, onTap: (_) {}),
              ]),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('AuthFrame is a no-op on mobile and framed on desktop',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const key = Key('inner');

    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpWidget(const MaterialApp(
        home: AuthFrame(child: SizedBox.expand(key: key))));
    expect(tester.getSize(find.byKey(key)), const Size(400, 800));

    tester.view.physicalSize = const Size(1400, 900);
    await tester.pumpWidget(const MaterialApp(
        home: AuthFrame(child: SizedBox.expand(key: key))));
    expect(tester.getSize(find.byKey(key)).width, AuthFrame.cardWidth);
    expect(tester.takeException(), isNull);
  });
}
