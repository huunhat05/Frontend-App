import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/models/billing.dart';
import '../../theme/app_colors.dart';
import '../../widgets/pro/pro_badge.dart';

/// Vẽ ảnh PNG "phiếu chuyển khoản" để lưu vào thư viện: mã QR + số tiền + thông
/// tin chuyển khoản. App ngân hàng quét QR từ ảnh; phần chữ để người dùng đối
/// chiếu khi mở lại ảnh sau.
///
/// Vẽ thẳng bằng Canvas (không chụp widget) nên ảnh luôn đủ nét và có lề trắng
/// quanh QR, không phụ thuộc giao diện đang hiển thị.
abstract final class QrImageExport {
  static const double _width = 360;
  static const double _pad = 28;
  static const double _qrSize = 264;
  static const double _pixelRatio = 3; // 1080px chiều ngang

  static bool canExport(CheckoutSession s) =>
      (s.qrPayload?.trim().isNotEmpty ?? false) || (s.qrImageUrl?.trim().isNotEmpty ?? false);

  static Future<Uint8List> render(CheckoutSession s) async {
    final qrImage = await _loadQrImage(s);
    try {
      return await _draw(s, qrImage);
    } finally {
      qrImage?.dispose();
    }
  }

  static Future<Uint8List> _draw(CheckoutSession s, ui.Image? qrImage) async {
    const contentWidth = _width - _pad * 2;

    final titleStyle = GoogleFonts.baloo2(fontSize: 20, fontWeight: FontWeight.w700, color: ProColors.ink);
    final amountStyle =
        GoogleFonts.baloo2(fontSize: 30, fontWeight: FontWeight.w800, color: ProColors.violet, height: 1);
    final mutedStyle = GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted);
    final valueStyle = GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w700, color: ProColors.ink);
    // TextPainter đo chữ ngay — font chưa nạp xong sẽ bị đo/vẽ bằng font dự phòng.
    // Font đóng gói sẵn trong assets nên thường xong ngay; lỗi thì vẫn vẽ bằng font dự phòng.
    try {
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 3));
    } catch (_) {}

    final title = _text('Snaf Pro · ${s.cycle.label}', titleStyle, contentWidth, align: TextAlign.center);
    final subtitle =
        _text('Quét mã bằng app ngân hàng để thanh toán', mutedStyle, contentWidth, align: TextAlign.center);
    final amount = _text(formatVnd(s.amount), amountStyle, contentWidth, align: TextAlign.center);

    final rows = <(String, String, bool)>[
      if (s.bankName != null) ('Ngân hàng', s.bankName!, false),
      if (s.accountNumber != null) ('Số tài khoản', s.accountNumber!, false),
      if (s.accountName != null) ('Chủ tài khoản', s.accountName!, false),
      if (s.transferNote != null) ('Nội dung', s.transferNote!, true),
    ];
    const labelWidth = 104.0;
    final rowPainters = [
      for (final (label, value, highlight) in rows)
        (
          _text(label, mutedStyle, labelWidth),
          _text(value, highlight ? valueStyle.copyWith(color: ProColors.violet) : valueStyle,
              contentWidth - labelWidth,
              align: TextAlign.end),
        ),
    ];
    final deadline = DateFormat('HH:mm, dd/MM/yyyy').format(s.localDeadline);
    final footer = _text('Mã hết hạn lúc $deadline\nGiữ nguyên nội dung khi chuyển khoản',
        mutedStyle.copyWith(fontSize: 11, height: 1.4), contentWidth,
        align: TextAlign.center);

    const rowGap = 10.0;
    final rowsHeight = rowPainters.fold<double>(
        0, (h, r) => h + (r.$1.height > r.$2.height ? r.$1.height : r.$2.height) + rowGap * 2);
    final height = _pad +
        title.height +
        4 +
        subtitle.height +
        20 +
        _qrSize +
        20 +
        amount.height +
        (rowPainters.isEmpty ? 0 : 18 + rowsHeight) +
        16 +
        footer.height +
        _pad;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_pixelRatio);
    canvas.drawRect(Rect.fromLTWH(0, 0, _width, height), Paint()..color = AppColors.background);

    var y = _pad;
    title.paint(canvas, Offset(_pad, y));
    y += title.height + 4;
    subtitle.paint(canvas, Offset(_pad, y));
    y += subtitle.height + 20;

    const qrLeft = (_width - _qrSize) / 2;
    final qrRect = Rect.fromLTWH(qrLeft, y, _qrSize, _qrSize);
    if (qrImage != null) {
      // Ảnh QR dự phòng có thể không có lề trắng riêng → chừa thêm lề.
      paintImage(
          canvas: canvas,
          rect: qrRect.deflate(12),
          image: qrImage,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none);
    } else {
      canvas.save();
      canvas.translate(qrLeft, y);
      _qrPainter(s.qrPayload!).paint(canvas, const Size(_qrSize, _qrSize));
      canvas.restore();
    }
    y += _qrSize + 20;
    amount.paint(canvas, Offset(_pad, y));
    y += amount.height;

    if (rowPainters.isNotEmpty) {
      y += 18;
      final divider = Paint()
        ..color = AppColors.proDivider
        ..strokeWidth = 1;
      for (var i = 0; i < rowPainters.length; i++) {
        final (label, value) = rowPainters[i];
        final rowHeight = label.height > value.height ? label.height : value.height;
        if (i > 0) canvas.drawLine(Offset(_pad, y), Offset(_width - _pad, y), divider);
        y += rowGap;
        label.paint(canvas, Offset(_pad, y + (rowHeight - label.height) / 2));
        value.paint(canvas, Offset(_pad + labelWidth, y + (rowHeight - value.height) / 2));
        y += rowHeight + rowGap;
      }
    }
    y += 16;
    footer.paint(canvas, Offset(_pad, y));

    final picture = recorder.endRecording();
    final ui.Image image;
    try {
      image = await picture.toImage((_width * _pixelRatio).round(), (height * _pixelRatio).round());
    } finally {
      picture.dispose();
    }
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Không mã hoá được ảnh PNG');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Có chuỗi VietQR thì tự vẽ (trả null); không thì tải ảnh QR dự phòng.
  static Future<ui.Image?> _loadQrImage(CheckoutSession s) async {
    if (s.qrPayload?.trim().isNotEmpty ?? false) return null;
    final url = s.qrImageUrl!;
    final data = await NetworkAssetBundle(Uri.parse(url)).load(url).timeout(const Duration(seconds: 15));
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  // Cùng kiểu với QR trên màn thanh toán.
  static QrPainter _qrPainter(String payload) => QrPainter(
        data: payload,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ProColors.ink),
        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: ProColors.ink),
      );

  static TextPainter _text(String text, TextStyle style, double maxWidth, {TextAlign align = TextAlign.start}) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textAlign: align,
        textDirection: ui.TextDirection.ltr,
      )..layout(minWidth: align == TextAlign.start ? 0 : maxWidth, maxWidth: maxWidth);
}
