import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/data/models/entitlements.dart';
import 'package:snaf/providers/subscription_provider.dart';
import 'package:snaf/widgets/camera/camera_controls.dart';
import 'package:snaf/widgets/camera/camera_overlay.dart';
import 'package:snaf/widgets/camera/camera_placeholders.dart';

class _FixedEntitlements extends EntitlementsNotifier {
  _FixedEntitlements(this.value);
  final Entitlements value;

  @override
  Future<Entitlements?> build() async => value;
}

Entitlements _free() => const Entitlements(
      plan: PlanType.free,
      photoAnalysis: Quota(limit: 3, used: 1, remaining: 2),
      suggestion: Quota(limit: 1, used: 0, remaining: 1),
      coach: Quota(limit: 5, used: 5, remaining: 0),
      historyDays: 30,
      coachHistoryDays: 7,
    );

Widget _wrap(Widget child, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  testWidgets('placeholders render their texts', (tester) async {
    await tester.pumpWidget(_wrap(const CameraLoadingPlaceholder()));
    expect(find.text('Đang khởi động camera...'), findsOneWidget);

    var tapped = 0;
    await tester.pumpWidget(_wrap(CameraPermissionDeniedPlaceholder(
      permanent: false,
      onRetry: () => tapped++,
    )));
    expect(find.text('Camera chưa được kết nối'), findsOneWidget);
    expect(find.text('Cấp quyền'), findsOneWidget);
    await tester.tap(find.text('Cấp quyền'));
    expect(tapped, 1);

    await tester.pumpWidget(_wrap(CameraPermissionDeniedPlaceholder(
      permanent: true,
      onRetry: () {},
    )));
    expect(find.text('Mở Cài đặt'), findsOneWidget);

    await tester.pumpWidget(_wrap(CameraErrorPlaceholder(
      message: 'Lỗi thử',
      onRetry: () => tapped++,
    )));
    expect(find.text('Lỗi thử'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(tapped, 2);
  });

  testWidgets('controls and overlay render and respond to taps',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(Column(
      children: [
        CameraOptionButton(icon: Icons.photo_library_rounded, onTap: () => taps++),
        CameraShutterButton(isBusy: false, onTap: () => taps++),
        CameraReviewActionButton(
            icon: Icons.check_rounded, primary: true, onTap: () => taps++),
        const SizedBox(
            width: 100, height: 100, child: CameraCornerBracketOverlay()),
      ],
    )));
    await tester.tap(find.byIcon(Icons.photo_library_rounded));
    await tester.tap(find.byIcon(Icons.camera_alt_rounded));
    await tester.tap(find.byIcon(Icons.check_rounded));
    expect(taps, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shutter is disabled while busy', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
        _wrap(CameraShutterButton(isBusy: true, onTap: () => taps++)));
    await tester.tap(find.byIcon(Icons.camera_alt_rounded));
    expect(taps, 0);
  });

  testWidgets('photo quota chip shows remaining for Free plan', (tester) async {
    await tester.pumpWidget(_wrap(
      const CameraPhotoQuotaChip(),
      overrides: [
        entitlementsProvider.overrideWith(() => _FixedEntitlements(_free())),
      ],
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('2/3 lượt AI'), findsOneWidget);
  });
}
