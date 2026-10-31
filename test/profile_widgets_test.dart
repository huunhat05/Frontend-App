import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/profile_provider.dart';
import 'package:snaf/providers/home_provider.dart';
import 'package:snaf/providers/nutrition_provider.dart';
import 'helpers/fake_repositories.dart';
import 'package:snaf/screens/main/profile_screen.dart';
import 'package:snaf/widgets/profile/profile_settings.dart';

class _FakeAuth extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

void main() {
  testWidgets('ProfileScreen renders header, sections and settings',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
        homeRepositoryProvider.overrideWithValue(FakeHomeRepository()),
        nutritionRepositoryProvider.overrideWithValue(FakeNutritionRepository()),
        authNotifierProvider.overrideWith(_FakeAuth.new),
        currentUserEmailProvider.overrideWith((_) async => 'an@snaf.vn'),
      ],
      child: const MaterialApp(home: ProfileScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    expect(find.text('an@snaf.vn'), findsOneWidget);
    expect(find.text('Chuỗi ngày'), findsOneWidget);
    expect(find.text('Chỉ số cơ thể'), findsOneWidget);
    expect(find.text('Tài khoản'), findsOneWidget);
    expect(find.text('Chỉnh sửa hồ sơ'), findsWidgets);
    expect(find.text('Đổi mật khẩu'), findsOneWidget);
    expect(find.text('Đăng xuất'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('ProfileSettingsGroup lists items with trailing text',
      (tester) async {
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProfileSettingsGroup(items: [
          ProfileSettingItem(
              icon: Icons.star_rounded,
              label: 'Đánh giá Snaf',
              trailing: '5★',
              onTap: () => tapped++),
          ProfileSettingItem(
              icon: Icons.info_outline_rounded,
              label: 'Về Snaf',
              onTap: () {}),
        ]),
      ),
    ));
    expect(find.text('5★'), findsOneWidget);
    await tester.tap(find.text('Đánh giá Snaf'));
    expect(tapped, 1);
    expect(find.text('Về Snaf'), findsOneWidget);
  });
}
