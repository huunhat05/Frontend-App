import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/widgets/app_toast.dart';

Widget _host(void Function(BuildContext) onPressed) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => onPressed(context),
            child: const Text('go'),
          ),
        ),
      ),
    );

void main() {
  testWidgets('toast hiện, toast mới thay toast cũ, tự ẩn', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(_host((c) => ctx = c));
    await tester.tap(find.text('go'));

    AppToast.error(ctx, 'Lỗi A');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Lỗi A'), findsOneWidget);
    expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);

    AppToast.success(ctx, 'Đã lưu');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Lỗi A'), findsNothing);
    expect(find.text('Đã lưu'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu'), findsNothing);
  });

  testWidgets('chạm để đóng toast', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(_host((c) => ctx = c));
    await tester.tap(find.text('go'));

    AppToast.info(ctx, 'Kiểm tra email');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra email'));
    await tester.pumpAndSettle();
    expect(find.text('Kiểm tra email'), findsNothing);
  });
}
