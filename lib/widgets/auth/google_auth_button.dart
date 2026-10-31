import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';

/// Nút đăng nhập Google dùng chung cho login/signup: NeuButton "Google"
/// full-width, gọi [onPressed] (luồng `authenticate()`).
class GoogleAuthButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool isLoading;
  final bool compact;

  const GoogleAuthButton({
    super.key,
    required this.onPressed,
    required this.isLoading,
    required this.compact,
  });

  static final _label = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w600,
    color: Colors.black, letterSpacing: -0.17,
  );

  @override
  Widget build(BuildContext context) {
    final height = compact ? 48.0 : 52.0;
    final depth = compact ? NeuDepth.m : NeuDepth.l;

    return NeuButton(
      onPressed: onPressed,
      loading: isLoading,
      semanticLabel: 'Google',
      tone: NeuTones.authWhite,
      height: height,
      depth: depth,
      spinnerColor: AppColors.violetInk,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.g_mobiledata_rounded,
              size: 24, color: Colors.black87),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Google',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _label,
            ),
          ),
        ],
      ),
    );
  }
}
