import 'package:flutter/material.dart';

import '../neu/neu.dart';

/// Màu dùng chung cho màn kết quả phân tích dinh dưỡng.
abstract final class ResultStyle {
  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE9D5FF), Color(0xFFFBCFE8)],
  );

  static const purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
  );

  static const yellowGradient = LinearGradient(
    colors: [Color(0xFFFCD34D), Color(0xFFFBBF24)],
  );
  static const greenGradient = LinearGradient(
    colors: [Color(0xFF34D399), Color(0xFF22C55E)],
  );

  static const ink = Color(0xFF1F2937);
  static const muted = Color(0xFF6B7280);
  static const accentPurple = Color(0xFF5826A8);
}

/// Nhãn nút 1 dòng: tự thu nhỏ thay vì xuống dòng khi text scale lớn. [icon]
/// (nếu có) đứng trước chữ; nút đặc tự ép icon sang màu trắng.
class ResultButtonLabel extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? iconColor;
  const ResultButtonLabel(this.text, {super.key, this.icon, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: NeuText.button16Ink),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: icon == null
          ? label
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 6),
                Flexible(child: label),
              ],
            ),
    );
  }
}
