import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../theme/neu_tokens.dart';

enum AppToastType { success, error, info }

/// Thông báo nổi (toast) dùng chung toàn app — thay cho SnackBar đỏ/tím đặc.
///
/// - Hiện ở mép TRÊN, trong root Overlay → nằm trên bottom sheet/dialog, không
///   bị bàn phím hay thanh nav dưới che (SnackBar cũ bị sheet che mất).
/// - Thẻ sáng cùng tông nền neu, bóng mềm; màu trạng thái chỉ nằm ở huy hiệu
///   icon bên trái.
/// - Toast mới thay toast cũ (không xếp hàng). Chạm để đóng, vuốt lên/ngang
///   để bỏ qua. Rộng tối đa 440px, căn giữa.
abstract final class AppToast {
  static _ToastHandle? _current;

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppToastType.success);

  static void error(BuildContext context, String message) =>
      show(context, message, type: AppToastType.error);

  static void info(BuildContext context, String message, {IconData? icon}) =>
      show(context, message, type: AppToastType.info, icon: icon);

  static void show(
    BuildContext context,
    String message, {
    AppToastType type = AppToastType.info,
    IconData? icon,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _current?.dismiss(immediate: true);
    final handle = _ToastHandle();
    _current = handle;
    handle.entry = OverlayEntry(
      builder: (_) => _ToastHost(
        handle: handle,
        // Lỗi thường dài hơn và cần đọc kỹ → giữ lâu hơn một chút.
        duration: Duration(
          milliseconds: type == AppToastType.error ? 4200 : 3000,
        ),
        child: _ToastCard(message: message, type: type, icon: icon),
      ),
    );
    overlay.insert(handle.entry!);
  }

  /// Đóng toast đang hiện (nếu có).
  static void hide() => _current?.dismiss();
}

class _ToastHandle {
  OverlayEntry? entry;
  _ToastHostState? state;
  bool _removed = false;

  void dismiss({bool immediate = false}) {
    if (_removed) return;
    if (immediate || state == null) {
      remove();
    } else {
      state!.close();
    }
  }

  void remove() {
    if (_removed) return;
    _removed = true;
    entry?.remove();
    if (AppToast._current == this) AppToast._current = null;
  }
}

class _ToastHost extends StatefulWidget {
  final _ToastHandle handle;
  final Duration duration;
  final Widget child;

  const _ToastHost({
    required this.handle,
    required this.duration,
    required this.child,
  });

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 200),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeInCubic,
  );
  final _upKey = UniqueKey();
  final _sideKey = UniqueKey();
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.handle.state = this;
    _ctrl.forward();
    _timer = Timer(widget.duration, close);
  }

  Future<void> close() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    await _ctrl.reverse();
    widget.handle.remove();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = math.min(mq.size.width - 32, 440.0);
    return Positioned(
      top: mq.padding.top + 12,
      left: (mq.size.width - width) / 2,
      width: width,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) {
          final t = _curve.value;
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -24),
              child: child,
            ),
          );
        },
        child: Dismissible(
          key: _upKey,
          direction: DismissDirection.up,
          onDismissed: (_) => widget.handle.remove(),
          child: Dismissible(
            key: _sideKey,
            direction: DismissDirection.horizontal,
            onDismissed: (_) => widget.handle.remove(),
            child: GestureDetector(
              onTap: close,
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastCard extends StatelessWidget {
  final String message;
  final AppToastType type;
  final IconData? icon;

  const _ToastCard({required this.message, required this.type, this.icon});

  static const _surface = AppColors.cardBgSoft;
  static const _ink = AppColors.plumInk;

  (NeuTone, IconData) get _style => switch (type) {
        AppToastType.success => (NeuTones.success, Icons.check_rounded),
        AppToastType.error => (NeuTones.error, Icons.priority_high_rounded),
        AppToastType.info => (NeuTones.violet, Icons.info_outline_rounded),
      };

  @override
  Widget build(BuildContext context) {
    final (tone, defaultIcon) = _style;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: AppColors.lavenderShadowA18,
            offset: Offset(0, 10),
            blurRadius: 28,
            spreadRadius: -6,
          ),
          BoxShadow(
            color: AppColors.lavenderShadowA08,
            offset: Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tone.base,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon ?? defaultIcon, size: 20, color: tone.onColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
