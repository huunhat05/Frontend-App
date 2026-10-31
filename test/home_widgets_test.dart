import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/home_provider.dart';
import 'package:snaf/providers/nutrition_provider.dart';
import 'helpers/fake_repositories.dart';
import 'package:snaf/screens/main/home_screen.dart';
import 'package:snaf/widgets/home/home_states.dart';

class _FakeAuth extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

void main() {
  testWidgets('HomeScreen shows skeleton then content', (tester) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        homeRepositoryProvider.overrideWithValue(FakeHomeRepository()),
        nutritionRepositoryProvider.overrideWithValue(FakeNutritionRepository()),
        authNotifierProvider.overrideWith(_FakeAuth.new),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    expect(find.byType(HomeSkeleton), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    expect(find.byType(HomeSkeleton), findsNothing);
    expect(find.text('Nhiệm vụ hôm nay'), findsOneWidget);
    expect(find.text('Thành tích'), findsOneWidget);

    // Chờ các request còn lại kết thúc.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('HomeError shows message and retries', (tester) async {
    var retried = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeError(message: 'Tải lỗi', onRetry: () => retried++),
      ),
    ));
    expect(find.text('Tải lỗi'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(retried, 1);
  });
}
