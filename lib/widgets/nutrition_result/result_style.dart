import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

/// Màu dùng chung cho màn kết quả phân tích dinh dưỡng.
abstract final class ResultStyle {
  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.purple200, AppColors.pink200],
  );

  static const purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.violet400, AppColors.indigo400],
  );

  static const yellowGradient = LinearGradient(
    colors: [AppColors.amber300, AppColors.amber400],
  );
  static const greenGradient = LinearGradient(
    colors: [AppColors.emerald400, AppColors.green500],
  );

  static const ink = AppColors.ink;
  static const muted = AppColors.textSecondary;
  static const accentPurple = AppColors.violetInk;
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
