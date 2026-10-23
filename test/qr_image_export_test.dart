import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/billing.dart';
import 'package:snaf/screens/pro/qr_image_export.dart';

CheckoutSession _session({String? qrPayload = '00020101021238570010A000000727', String? qrImageUrl}) =>
    CheckoutSession(
      id: 'co_1',
      cycle: BillingCycle.monthly,
      method: PaymentMethod.bankQr,
      amount: 49000,
      expiresAt: DateTime(2026, 1, 1, 10, 15),
      qrPayload: qrPayload,
      qrImageUrl: qrImageUrl,
      bankName: 'MB Bank',
      accountNumber: '0123 456 789',
      accountName: 'NGUYEN VAN A',
      transferNote: 'SNAF ABC123',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('canExport: cần chuỗi VietQR hoặc ảnh QR dự phòng', () {
    expect(QrImageExport.canExport(_session()), isTrue);
    expect(QrImageExport.canExport(_session(qrPayload: null, qrImageUrl: 'https://x/qr.png')), isTrue);
    expect(QrImageExport.canExport(_session(qrPayload: '  ')), isFalse);
    expect(QrImageExport.canExport(_session(qrPayload: null)), isFalse);
  });

  testWidgets('render ra PNG rộng 1080px', (tester) async {
    final bytes = (await tester.runAsync(() => QrImageExport.render(_session())))!;
    expect(bytes.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    // IHDR: chiều rộng big-endian ở byte 16..19.
    final width = bytes[16] << 24 | bytes[17] << 16 | bytes[18] << 8 | bytes[19];
    expect(width, 1080);

    final out = Platform.environment['QR_EXPORT_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
