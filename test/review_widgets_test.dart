import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/demo_provider.dart';
import 'package:snaf/widgets/review/review_comment.dart';
import 'package:snaf/widgets/review/review_parts.dart';
import 'package:snaf/widgets/review/review_sheet.dart';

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
  group('review comment helpers', () {
    test('joinReviewComment ghép lựa chọn nhanh và góp ý', () {
      expect(joinReviewComment(['Dễ dùng'], ' Tốt lắm '),
          'Dễ dùng$kReviewSep' 'Tốt lắm');
      expect(joinReviewComment(const [], ''), '');
    });

    test('splitReviewComment tách ngược khi khớp danh sách', () {
      final r = splitReviewComment('Dễ dùng, Giao diện đẹp${kReviewSep}Hay');
      expect(r.tags, ['Dễ dùng', 'Giao diện đẹp']);
      expect(r.text, 'Hay');
      final unknown = splitReviewComment('Góp ý tự do');
      expect(unknown.tags, isEmpty);
      expect(unknown.text, 'Góp ý tự do');
    });
  });

  testWidgets('ReviewSheet shows title, stars, and quick options after rating',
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
        home: Builder(
          builder: (context) => Scaffold(
            body: ReviewSheet(
              mode: ReviewSheetMode.prompt,
              toastContext: context,
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Bạn thấy Snaf thế nào?'), findsOneWidget);
    expect(find.text('Chạm vào sao để chấm điểm'), findsOneWidget);
    expect(find.text('Gửi đánh giá'), findsOneWidget);
    expect(find.text('Để sau'), findsOneWidget);

    await tester.tap(find.byType(ReviewStarPicker));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Chạm vào sao để chấm điểm'), findsNothing);
    expect(find.byType(ReviewChip), findsWidgets);
    expect(find.textContaining('Góp ý thêm'), findsWidgets);
  });

  testWidgets('ReviewThanks shows after submit state', (tester) async {
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReviewThanks(rating: 5, onClose: () => closed++),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Chúc bạn ăn ngon'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    expect(closed, 1);
  });
}
