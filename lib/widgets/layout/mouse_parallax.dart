import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Trạng thái chuột (đã làm mượt) dùng chung cho các lớp parallax và hiệu ứng
/// theo con trỏ trong một [MouseParallax].
class ParallaxController extends ChangeNotifier {
  /// Vị trí chuột chuẩn hoá về [-1, 1] quanh tâm vùng.
  Offset offset = Offset.zero;

  /// Vị trí con trỏ (px, toạ độ vùng [MouseParallax]); null khi chưa từng rê.
  Offset? pointer;

  /// 0 → 1: chuột đang ở trong vùng hay không (mờ dần khi rời đi).
  double presence = 0;

  void _changed() => notifyListeners();

  /// Controller của [MouseParallax] gần nhất (null nếu không có hoặc đã tắt).
  static ParallaxController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ParallaxScope>()?.controller;
}

/// Hiệu ứng mouse parallax: theo dõi vị trí chuột trong vùng [child] và cho
/// các [ParallaxLayer] bên trong dịch theo, mỗi lớp một độ sâu khác nhau.
///
/// - Giá trị được làm mượt (lerp) bằng Ticker nên chuyển động có độ trễ nhẹ
///   thay vì giật theo chuột; Ticker tự dừng khi đã đứng yên.
/// - Chỉ phần Transform/CustomPaint lắng nghe controller, phần con không build
///   lại.
/// - Thiết bị cảm ứng không có hover nên lớp đứng yên; tắt hẳn khi người dùng
///   bật giảm chuyển động (MediaQuery.disableAnimations).
class MouseParallax extends StatefulWidget {
  final Widget child;

  const MouseParallax({super.key, required this.child});

  @override
  State<MouseParallax> createState() => _MouseParallaxState();
}

class _MouseParallaxState extends State<MouseParallax>
    with SingleTickerProviderStateMixin {
  final _controller = ParallaxController();
  Offset _targetOffset = Offset.zero;
  Offset? _targetPointer;
  double _targetPresence = 0;
  Ticker? _ticker;

  // Tỉ lệ đuổi theo mỗi frame (~60fps): càng nhỏ càng "trôi".
  static const _easeOffset = 0.08;
  static const _easePointer = 0.22;
  static const _easePresence = 0.12;

  void _tick(Duration _) {
    final c = _controller;
    c.offset = Offset.lerp(c.offset, _targetOffset, _easeOffset)!;
    final p = _targetPointer;
    if (p != null) {
      c.pointer =
          c.pointer == null ? p : Offset.lerp(c.pointer, p, _easePointer);
    }
    c.presence += (_targetPresence - c.presence) * _easePresence;

    final settled = (c.offset - _targetOffset).distance < 0.001 &&
        (p == null || (c.pointer! - p).distance < 0.3) &&
        (c.presence - _targetPresence).abs() < 0.005;
    if (settled) {
      c.offset = _targetOffset;
      c.pointer = p;
      c.presence = _targetPresence;
      _ticker?.stop();
    }
    c._changed();
  }

  void _wake() {
    final t = _ticker ??= createTicker(_tick);
    if (!t.isActive) t.start();
  }

  void _onHover(PointerHoverEvent e, Size size) {
    if (size.isEmpty) return;
    _targetOffset = Offset(
      (e.localPosition.dx / size.width * 2 - 1).clamp(-1.0, 1.0),
      (e.localPosition.dy / size.height * 2 - 1).clamp(-1.0, 1.0),
    );
    _targetPointer = e.localPosition;
    _targetPresence = 1;
    _wake();
  }

  void _onExit(PointerExitEvent _) {
    _targetOffset = Offset.zero;
    _targetPresence = 0;
    _wake();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return _ParallaxScope(controller: null, child: widget.child);
    }
    return LayoutBuilder(
      builder: (context, c) => MouseRegion(
        opaque: false,
        hitTestBehavior: HitTestBehavior.translucent,
        onHover: (e) => _onHover(e, c.biggest),
        onExit: _onExit,
        child: _ParallaxScope(controller: _controller, child: widget.child),
      ),
    );
  }
}

class _ParallaxScope extends InheritedWidget {
  final ParallaxController? controller;

  const _ParallaxScope({required this.controller, required super.child});

  @override
  bool updateShouldNotify(_ParallaxScope old) => old.controller != controller;
}

/// Một lớp di chuyển theo chuột. [depth] là số px dịch tối đa khi chuột ở mép
/// vùng; số âm thì đi ngược chiều chuột (tạo cảm giác lớp ở xa).
class ParallaxLayer extends StatelessWidget {
  final double depth;
  final Widget child;

  const ParallaxLayer({super.key, required this.depth, required this.child});

  @override
  Widget build(BuildContext context) {
    final controller = ParallaxController.of(context);
    if (controller == null || depth == 0) return child;
    // RepaintBoundary: chỉ đổi transform khi chuột di chuyển, không vẽ lại con.
    return AnimatedBuilder(
      animation: controller,
      child: RepaintBoundary(child: child),
      builder: (context, child) =>
          Transform.translate(offset: controller.offset * depth, child: child),
    );
  }
}
