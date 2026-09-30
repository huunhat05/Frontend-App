import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../data/models/api_response.dart';
import '../../providers/auth_provider.dart';
import '../neu/neu.dart';
import 'google_web_button.dart';

/// Nút đăng nhập Google dùng chung cho login/signup.
///
/// - Mobile: NeuButton "Google" full-width, gọi [onPressed] (luồng
///   `authenticate()` cũ — không đổi).
/// - Web: google_sign_in ^7 không hỗ trợ `authenticate()`, nên hiển thị nút do
///   Google render (đặt trong khung neu) và lắng nghe `authenticationEvents`;
///   khi có account thì gọi [onAccount], lỗi -> [onError] (thông điệp tiếng Việt).
class GoogleAuthButton extends ConsumerStatefulWidget {
  final VoidCallback onPressed;
  final Future<void> Function(GoogleSignInAccount account) onAccount;
  final ValueChanged<String> onError;
  final bool isLoading;
  final bool compact;

  const GoogleAuthButton({
    super.key,
    required this.onPressed,
    required this.onAccount,
    required this.onError,
    required this.isLoading,
    required this.compact,
  });

  @override
  ConsumerState<GoogleAuthButton> createState() => _GoogleAuthButtonState();
}

class _GoogleAuthButtonState extends ConsumerState<GoogleAuthButton> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? _sub;
  bool _ready = false;

  static final _label = GoogleFonts.balooBhai2(
    fontSize: 17, fontWeight: FontWeight.w600,
    color: Colors.black, letterSpacing: -0.17,
  );

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _initWeb();
  }

  Future<void> _initWeb() async {
    try {
      final events = await ref.read(authRepositoryProvider).googleWebEvents();
      if (!mounted) return;
      _sub = events.listen(
        (event) {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            widget.onAccount(event.user);
          }
        },
        onError: (Object e) {
          if (e is GoogleSignInException &&
              e.code == GoogleSignInExceptionCode.canceled) {
            return;
          }
          widget.onError('Đăng nhập Google thất bại, vui lòng thử lại.');
        },
      );
      setState(() => _ready = true);
    } on ApiException catch (e) {
      if (mounted) widget.onError(e.friendlyMessage);
    } catch (_) {
      if (mounted) widget.onError('Không khởi tạo được đăng nhập Google.');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.compact ? 48.0 : 52.0;
    final depth = widget.compact ? NeuDepth.m : NeuDepth.l;

    if (!kIsWeb) {
      return NeuButton(
        onPressed: widget.onPressed,
        loading: widget.isLoading,
        semanticLabel: 'Google',
        tone: NeuTones.authWhite,
        height: height,
        depth: depth,
        spinnerColor: const Color(0xFF5826A8),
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

    // Web: khung neu chứa nút Google render sẵn (GIS button cao ~40px).
    return NeuSurface(
      tone: NeuTones.authWhite,
      radius: height / 2,
      depth: depth,
      height: height,
      child: Center(
        child: widget.isLoading || !_ready
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF5826A8),
                ),
              )
            : LayoutBuilder(
                builder: (_, c) => SizedBox(
                  height: 40,
                  child: buildGoogleRenderedButton(c.maxWidth - 24),
                ),
              ),
      ),
    );
  }
}
