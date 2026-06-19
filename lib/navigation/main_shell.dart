import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'navigation_types.dart';
import '../screens/main/camera_screen.dart';
import '../screens/main/home_screen.dart';
import '../screens/main/messages_screen.dart';
import '../screens/main/profile_screen.dart';
import '../screens/main/stats_screen.dart';

// ─── Inline SVG icons ─────────────────────────────────────────────────────────
//
// Slot layout:  [home/0] [stats/1] [camera FAB/2] [messages/3] [profile/4]
// _kSlotSvgs covers only the 4 non-FAB slots (home, stats, messages, profile).

const _kSvgHome = '''<svg width="38" height="38" viewBox="0 0 38 38" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip_nav_home)">
<circle cx="18.633" cy="18.633" r="18.633" fill="#EDD3E9"/>
<path d="M15.3447 28.4977V17.5371H21.9211V28.4977" stroke="black" stroke-width="2.19212" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M8.76855 14.2486L18.6331 6.57617L28.4976 14.2486V26.3053C28.4976 26.8866 28.2667 27.4442 27.8556 27.8553C27.4445 28.2664 26.8869 28.4974 26.3055 28.4974H10.9607C10.3793 28.4974 9.82171 28.2664 9.41061 27.8553C8.99951 27.4442 8.76855 26.8866 8.76855 26.3053V14.2486Z" stroke="black" stroke-width="2.19212" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<defs>
<clipPath id="clip_nav_home"><rect width="37.2661" height="37.2661" fill="white"/></clipPath>
</defs>
</svg>''';

const _kSvgStats = '''<svg width="38" height="38" viewBox="0 0 38 38" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip_nav_stats)">
<circle cx="18.633" cy="18.633" r="18.633" fill="#EED6E9"/>
<path d="M28.7276 22.8966C28.0303 24.5456 26.9397 25.9987 25.5511 27.1288C24.1625 28.2589 22.5182 29.0317 20.7619 29.3795C19.0057 29.7274 17.191 29.6397 15.4764 29.1242C13.7619 28.6086 12.1997 27.681 10.9265 26.4222C9.65335 25.1635 8.70789 23.612 8.17282 21.9035C7.63774 20.195 7.52935 18.3813 7.85711 16.6212C8.18487 14.8611 8.93881 13.2081 10.053 11.8067C11.1672 10.4053 12.6077 9.29811 14.2487 8.58203" stroke="black" stroke-width="2.19212" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M29.5934 18.633C29.5934 17.1936 29.3099 15.7683 28.7591 14.4385C28.2083 13.1087 27.4009 11.9004 26.3831 10.8826C25.3653 9.86486 24.1571 9.05751 22.8273 8.50669C21.4975 7.95587 20.0722 7.67236 18.6328 7.67236V18.633H29.5934Z" stroke="black" stroke-width="2.19212" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<defs>
<clipPath id="clip_nav_stats"><rect width="37.2661" height="37.2661" fill="white"/></clipPath>
</defs>
</svg>''';

const _kSvgCamera = '''<svg width="61" height="61" viewBox="0 0 61 61" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip_nav_camera)">
<circle cx="30.1417" cy="30.1417" r="30.1417" fill="#C7E0FB"/>
<path d="M30.1415 47.8719C39.9337 47.8719 47.8719 39.9337 47.8719 30.1415C47.8719 20.3493 39.9337 12.4111 30.1415 12.4111C20.3493 12.4111 12.4111 20.3493 12.4111 30.1415C12.4111 39.9337 20.3493 47.8719 30.1415 47.8719Z" stroke="black" stroke-width="3.54608" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M30.1416 23.0493V37.2336" stroke="black" stroke-width="3.54608" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M23.0496 30.1416H37.2339" stroke="black" stroke-width="3.54608" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<defs>
<clipPath id="clip_nav_camera"><rect width="60.2833" height="60.2833" fill="white"/></clipPath>
</defs>
</svg>''';

const _kSvgChat = '''<svg width="38" height="38" viewBox="0 0 38 38" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip_nav_chat)">
<circle cx="18.633" cy="18.633" r="18.633" fill="#C8E1FB"/>
<path d="M21.9211 9.86448V17.5369H11.1469L9.86448 18.8193V9.86448H21.9211ZM23.0172 7.67236H8.76842C8.47773 7.67236 8.19894 7.78784 7.99339 7.99339C7.78784 8.19894 7.67236 8.47773 7.67236 8.76842V24.1133L12.0566 19.729H23.0172C23.3079 19.729 23.5867 19.6136 23.7922 19.408C23.9978 19.2024 24.1133 18.9237 24.1133 18.633V8.76842C24.1133 8.47773 23.9978 8.19894 23.7922 7.99339C23.5867 7.78784 23.3079 7.67236 23.0172 7.67236ZM28.4975 12.0566H26.3054V21.9211H12.0566V24.1133C12.0566 24.404 12.1721 24.6828 12.3776 24.8883C12.5832 25.0939 12.862 25.2093 13.1527 25.2093H25.2093L29.5936 29.5936V13.1527C29.5936 12.862 29.4781 12.5832 29.2725 12.3776C29.067 12.1721 28.7882 12.0566 28.4975 12.0566Z" fill="black"/>
</g>
<defs>
<clipPath id="clip_nav_chat"><rect width="37.2661" height="37.2661" fill="white"/></clipPath>
</defs>
</svg>''';

const _kSvgProfile = '''<svg width="38" height="38" viewBox="0 0 38 38" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip_nav_profile)">
<circle cx="18.633" cy="18.633" r="18.633" fill="#C9E3FB"/>
<path d="M18.6335 7.67236C17.1941 7.67236 15.7688 7.95587 14.439 8.50669C13.1092 9.05751 11.9009 9.86486 10.8831 10.8826C8.82763 12.9382 7.67285 15.726 7.67285 18.633C7.67285 21.5399 8.82763 24.3278 10.8831 26.3833C11.9009 27.4011 13.1092 28.2084 14.439 28.7592C15.7688 29.3101 17.1941 29.5936 18.6335 29.5936C21.5404 29.5936 24.3283 28.4388 26.3838 26.3833C28.4393 24.3278 29.5941 21.5399 29.5941 18.633C29.5941 17.1936 29.3106 15.7683 28.7597 14.4385C28.2089 13.1087 27.4016 11.9004 26.3838 10.8826C25.366 9.86486 24.1577 9.05751 22.8279 8.50669C21.4981 7.95587 20.0728 7.67236 18.6335 7.67236ZM13.2299 25.5162C13.7012 24.5298 16.5729 23.5652 18.6335 23.5652C20.694 23.5652 23.5657 24.5298 24.037 25.5162C22.5464 26.7 20.6721 27.4015 18.6335 27.4015C16.5948 27.4015 14.7205 26.7 13.2299 25.5162ZM25.6044 23.9269C24.037 22.0198 20.2337 21.3731 18.6335 21.3731C17.0332 21.3731 13.2299 22.0198 11.6625 23.9269C10.5445 22.4692 9.86497 20.6278 9.86497 18.633C9.86497 13.7993 13.7998 9.86448 18.6335 9.86448C23.4671 9.86448 27.4019 13.7993 27.4019 18.633C27.4019 20.6278 26.7224 22.4692 25.6044 23.9269ZM18.6335 12.0566C16.5071 12.0566 14.7972 13.7665 14.7972 15.8928C14.7972 18.0192 16.5071 19.729 18.6335 19.729C20.7598 19.729 22.4697 18.0192 22.4697 15.8928C22.4697 13.7665 20.7598 12.0566 18.6335 12.0566ZM18.6335 17.5369C18.1974 17.5369 17.7792 17.3637 17.4709 17.0554C17.1626 16.747 16.9894 16.3289 16.9894 15.8928C16.9894 15.4568 17.1626 15.0386 17.4709 14.7303C17.7792 14.4219 18.1974 14.2487 18.6335 14.2487C19.0695 14.2487 19.4877 14.4219 19.796 14.7303C20.1043 15.0386 20.2775 15.4568 20.2775 15.8928C20.2775 16.3289 20.1043 16.747 19.796 17.0554C19.4877 17.3637 19.0695 17.5369 18.6335 17.5369Z" fill="black"/>
</g>
<defs>
<clipPath id="clip_nav_profile"><rect width="37.2661" height="37.2661" fill="white"/></clipPath>
</defs>
</svg>''';

const _kSlotSvgs = [_kSvgHome, _kSvgStats, _kSvgChat, _kSvgProfile];
const _kFabSvg = _kSvgCamera;
const _kA11yLabels = ['Home', 'Stats', 'Camera', 'Messages', 'Profile'];

// ─── Shell route ──────────────────────────────────────────────────────────────

final mainShellRoute = ShellRoute(
  builder: (_, __, child) => MainShell(child: child),
  routes: [
    GoRoute(
      path: AppRoutes.mainHome,
      pageBuilder: (_, __) => const NoTransitionPage(child: HomeScreen()),
    ),
    GoRoute(
      path: AppRoutes.mainStats,
      pageBuilder: (_, __) => const NoTransitionPage(child: StatsScreen()),
    ),
    GoRoute(
      path: AppRoutes.mainCamera,
      pageBuilder: (_, __) => const NoTransitionPage(child: CameraScreen()),
    ),
    GoRoute(
      path: AppRoutes.mainMessages,
      pageBuilder: (_, __) => const NoTransitionPage(child: MessagesScreen()),
    ),
    GoRoute(
      path: AppRoutes.mainProfile,
      pageBuilder: (_, __) => const NoTransitionPage(child: ProfileScreen()),
    ),
  ],
);

// ─── Shell scaffold ───────────────────────────────────────────────────────────

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  static const _tabs = [
    AppRoutes.mainHome,
    AppRoutes.mainStats,
    AppRoutes.mainCamera,
    AppRoutes.mainMessages,
    AppRoutes.mainProfile,
  ];

  int _currentIndex(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final i = _tabs.indexWhere((t) => path.startsWith(t));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;

    // Camera is a full-screen capture mode — hide the nav bar entirely
    // (no transition), letting the camera UI own the whole screen.
    if (path.startsWith(AppRoutes.mainCamera)) {
      return Scaffold(body: child);
    }

    final index = _currentIndex(context);
    return Scaffold(
      body: child,
      extendBody: true,
      bottomNavigationBar: _CurvedNavBar(
        currentIndex: index,
        onTap: (i) {
          if (i == 2) {
            // Remember the screen we left so the camera's close button can
            // return there instead of always falling back to Home.
            context.go('${AppRoutes.mainCamera}?from=$path');
          } else {
            context.go(_tabs[i]);
          }
        },
      ),
    );
  }
}

// ─── CurvedNavBar ─────────────────────────────────────────────────────────────
//
// Design:
//   • Pill-shaped bar with a gradient fill (pink → lavender → blue).
//   • A curved "notch" cut into the top of the bar follows the active
//     regular tab and animates smoothly via CustomPainter.
//   • The active icon floats UP into the notch with a white ring.
//   • The camera FAB sits at the fixed centre slot, always elevated.
//     When the FAB is active the notch disappears (plain pill shape).
//
// Sizing:
//                   ←— _extraH=30 —→  (headroom for floating icon)
//   ┌───────────────────────────────────────┐  ─┐
//   │     [●]   ○    ⊕    ○    ○            │   │  _barH + _extraH = 98
//   │  ╭──────────────────────────────╮    │   │
//   │  │ pill with notch under [●]    │    │  ─┘  _barH = 68
//   │  ╰──────────────────────────────╯    │
//   └───────────────────────────────────────┘

class _CurvedNavBar extends StatelessWidget {
  final int currentIndex; // 0..4
  final ValueChanged<int> onTap;

  const _CurvedNavBar({required this.currentIndex, required this.onTap});

  static const double _barH = 58.0;
  static const double _activeSize = 46.0;
  static const double _inactiveSize = 34.0;
  static const double _fabSize = 64.0;
  static const double _extraH = 28.0;
  // Inset the icon row so edge tabs clear the bar's rounded corners — this is
  // what keeps the active-tab notch from overrunning the corner (the old bug).
  static const double _sidePad = 24.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: SizedBox(
          height: _barH + _extraH,
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final track = w - _sidePad * 2;
              // slot 2 (camera) always lands exactly at w/2.
              double cx(int slot) => _sidePad + track * (slot + 0.5) / 5;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // 1. Gradient pill + animated notch
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _barH,
                    child: _AnimatedNotchBar(
                      notchCenterX: cx(currentIndex),
                      showNotch: currentIndex != 2,
                      width: w,
                      height: _barH,
                    ),
                  ),

                  // 2. Regular nav items — slots 0, 1, 3, 4
                  for (int slot = 0; slot < 5; slot++)
                    if (slot != 2) _buildNavItem(slot, cx(slot)),

                  // 3. Camera FAB — always at center slot 2
                  Positioned(
                    left: cx(2) - _fabSize / 2,
                    bottom: _barH - _fabSize / 2 - 8,
                    child: _buildFab(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // slot 0,1 → icon index 0,1 — slot 3,4 → icon index 2,3
  int _iconIndex(int slot) => slot > 2 ? slot - 1 : slot;

  Widget _buildNavItem(int slot, double centerX) {
    final isActive = slot == currentIndex;
    final size = isActive ? _activeSize : _inactiveSize;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      // Keep icon horizontally centred in its slot as it resizes.
      left: centerX - size / 2,
      bottom: isActive
          ? _barH - _activeSize / 2 - 4 // float above bar into notch
          : (_barH - _inactiveSize) / 2, // sit vertically centred in bar
      child: ExcludeFocus(
        excluding: true,
        child: Semantics(
          label: _kA11yLabels[slot],
          button: true,
          selected: isActive,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap(slot);
            },
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: isActive ? 1.0 : 0.65,
                child: SvgPicture.string(
                  _kSlotSvgs[_iconIndex(slot)],
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFab() {
    final isActive = currentIndex == 2;
    return ExcludeFocus(
      excluding: true,
      child: Semantics(
        label: 'Camera',
        button: true,
        selected: isActive,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap(2);
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: isActive ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            child: Container(
              width: _fabSize,
              height: _fabSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              // The camera SVG carries its own circle (#C7E0FB); render it
              // edge-to-edge so it reads as the largest, primary action.
              child: SvgPicture.string(_kFabSvg, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Animated notch bar ───────────────────────────────────────────────────────
// Wraps CustomPainter in a StatefulWidget so the notch can tween between
// positions rather than snapping when the active tab changes.

class _AnimatedNotchBar extends StatefulWidget {
  final double notchCenterX;
  final double width;
  final double height;
  final bool showNotch;

  const _AnimatedNotchBar({
    required this.notchCenterX,
    required this.width,
    required this.height,
    required this.showNotch,
  });

  @override
  State<_AnimatedNotchBar> createState() => _AnimatedNotchBarState();
}

class _AnimatedNotchBarState extends State<_AnimatedNotchBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _posAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 290),
    )..value = 1;
    _posAnim = AlwaysStoppedAnimation(widget.notchCenterX);
  }

  @override
  void didUpdateWidget(covariant _AnimatedNotchBar old) {
    super.didUpdateWidget(old);
    if (old.notchCenterX != widget.notchCenterX) {
      _posAnim = Tween<double>(
        begin: old.notchCenterX,
        end: widget.notchCenterX,
      ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _posAnim,
      builder: (_, __) => CustomPaint(
        size: Size(widget.width, widget.height),
        painter: _NavBarPainter(
          notchCenterX: _posAnim.value,
          showNotch: widget.showNotch,
        ),
      ),
    );
  }
}

// ─── NavBar CustomPainter ─────────────────────────────────────────────────────
// Pill-shaped bar (radius = h/2) with an optional smooth cubic-bezier notch
// at `notchCenterX`. Fill is a horizontal gradient matching the Figma palette.

class _NavBarPainter extends CustomPainter {
  final double notchCenterX;
  final bool showNotch;

  static const double _notchW = 60.0; // total width of notch opening
  static const double _notchD = 24.0; // depth of the notch from bar top
  static const double _radius = 20.0; // rounded-rect corner (not full pill)

  const _NavBarPainter({required this.notchCenterX, required this.showNotch});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = _buildPath(w, h);

    // Soft shadow
    canvas.drawShadow(path, const Color(0x45000000), 10, false);

    // Gradient fill: pink → lavender → light blue
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFF8DAEC), // soft pink
          Color(0xFFF2ECF6), // light lavender
          Color(0xFFD8E7FB), // light blue
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, fillPaint);

    // Subtle violet glow around the FAB zone
    canvas.save();
    canvas.clipPath(path);
    final glowCenter = Offset(w * 0.60, h * 0.80);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF9CA8F2).withOpacity(0.45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: 65));
    canvas.drawCircle(glowCenter, 65, glowPaint);
    canvas.restore();
  }

  Path _buildPath(double w, double h) {
    final r = _radius; // rounded-rect corner

    if (!showNotch) {
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r)),
        );
    }

    const shoulder = 14.0; // horizontal blend on each side of the notch

    // Keep the whole scoop (incl. its blend shoulders) inside the bar so it can
    // never overrun a rounded corner — the root cause of the old edge glitch.
    final nc = notchCenterX.clamp(_notchW / 2 + r, w - _notchW / 2 - r);
    final nL = nc - _notchW / 2;
    final nR = nc + _notchW / 2;

    // Where the flat top meets the notch blend — clamped to the straight edge.
    final leftBlend = (nL - shoulder).clamp(r, w - r);
    final rightBlend = (nR + shoulder).clamp(r, w - r);

    // top-left corner → flat top → notch scoop → flat top → top-right corner
    // → right edge → bottom → left edge → close.
    return Path()
      ..moveTo(r, 0)
      ..lineTo(leftBlend, 0)
      // left shoulder (cubic bezier — eases down into the scoop)
      ..cubicTo(nL + shoulder * 0.5, 0, nL + shoulder * 0.5, _notchD,
          nc - _notchW * 0.18, _notchD)
      // scoop bottom (slight S-curve at the base for softness)
      ..cubicTo(nc - 6, _notchD, nc + 6, _notchD, nc + _notchW * 0.18, _notchD)
      // right shoulder (eases back up to the flat top)
      ..cubicTo(nR - shoulder * 0.5, _notchD, nR - shoulder * 0.5, 0, rightBlend, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _NavBarPainter old) =>
      old.notchCenterX != notchCenterX || old.showNotch != showNotch;
}
