import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:snaf/main.dart';

void main() {
  testWidgets('SnafApp builds without throwing', (WidgetTester tester) async {
    // SharedPreferences rỗng để provider auth / onboarding không ném MissingPluginException trong môi trường test.
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(child: SnafApp()),
    );

    // Một lần pump là đủ để kiểm tra widget tree dựng được; pumpAndSettle sẽ treo vì CachedNetworkImage và splash delay của onboarding.
    expect(find.byType(SnafApp), findsOneWidget);
  });
}
