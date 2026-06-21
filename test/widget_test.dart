import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:snaf/main.dart';

void main() {
  testWidgets('SnafApp builds without throwing', (WidgetTester tester) async {
    // Provide a blank SharedPreferences store so the auth / onboarding
    // providers do not throw MissingPluginException in the test environment.
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(child: SnafApp()),
    );

    // One pump is enough to confirm the widget tree assembles; pumpAndSettle
    // would hang on CachedNetworkImage and the onboarding splash delay.
    expect(find.byType(SnafApp), findsOneWidget);
  });
}
