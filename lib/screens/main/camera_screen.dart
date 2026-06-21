import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../navigation/navigation_types.dart';

// ─── Text styles (hoisted to static fields — same convention as home_screen) ──
// Using GoogleFonts.inter to match the original camera_screen design.

class _CS {
  static final title = GoogleFonts.inter(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static final placeholder = GoogleFonts.inter(
    color: Colors.white54,
    fontSize: 14,
  );
  static final placeholderDenied = GoogleFonts.inter(
    color: Colors.white70,
    fontSize: 13,
    height: 1.5,
  );
  static final buttonLabel = GoogleFonts.inter(
    color: Colors.white70,
    fontSize: 11,
  );
  static final settingsButton = GoogleFonts.inter(
    color: Colors.white,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
}

// ─── Permission state ─────────────────────────────────────────────────────────

enum _CameraPermission { unknown, granted, denied, permanentlyDenied }

// ─── Camera Screen ────────────────────────────────────────────────────────────

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  // Camera controller and available cameras.
  CameraController? _controller;
  List<CameraDescription> _cameras = [];

  // Which camera is active (0 = back, 1 = front typically).
  int _activeCameraIndex = 0;

  // Permission state.
  _CameraPermission _permission = _CameraPermission.unknown;

  // Whether takePicture / gallery pick is in progress (prevent double-tap).
  bool _isBusy = false;

  // Error message shown in the preview area on unexpected failures.
  String? _errorMessage;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Kick off permission + init on first frame so context is available.
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestAndInit());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      // Release the camera while the app is backgrounded.
      // NOTE: _controller is set to null inside _disposeController(), so the
      // resumed branch below uses "_controller == null" as its guard — the
      // old pattern (checking controller != null at the top of this method)
      // was intentionally removed because it would prevent re-init after
      // background with a nulled controller.
      _disposeController();
    } else if (state == AppLifecycleState.resumed) {
      // Re-check permission and re-initialise.  Using _requestAndInit() also
      // recovers the case where the user granted the permission from system
      // Settings and then returned to the app.
      if (_permission == _CameraPermission.granted && _controller == null) {
        _initController(_activeCameraIndex);
      } else if (_permission == _CameraPermission.permanentlyDenied) {
        // Re-check — user may have just granted from Settings.
        _requestAndInit();
      }
    }
  }

  // ── Permission & initialisation ────────────────────────────────────────────

  Future<void> _requestAndInit() async {
    final status = await Permission.camera.request();
    if (!mounted) return;

    _CameraPermission perm;
    if (status.isGranted) {
      perm = _CameraPermission.granted;
    } else if (status.isPermanentlyDenied) {
      perm = _CameraPermission.permanentlyDenied;
    } else {
      perm = _CameraPermission.denied;
    }

    setState(() => _permission = perm);

    if (perm == _CameraPermission.granted) {
      await _initController(_activeCameraIndex);
    }
  }

  Future<void> _initController(int cameraIndex) async {
    // Fetch available cameras once.
    if (_cameras.isEmpty) {
      try {
        _cameras = await availableCameras();
      } catch (e) {
        if (!mounted) return;
        setState(() => _errorMessage = 'Không tìm thấy camera: $e');
        return;
      }
    }

    if (_cameras.isEmpty) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Thiết bị không có camera.');
      return;
    }

    // Clamp index defensively.
    final index = cameraIndex.clamp(0, _cameras.length - 1);

    // Dispose any previous controller before creating a new one.
    await _disposeController();

    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      // Audio not needed for still capture.
      enableAudio: false,
      // Improve startup on some Android devices.
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Lỗi khởi động camera: $e');
      return;
    }

    if (!mounted) return;

    setState(() {
      _controller = controller;
      _activeCameraIndex = index;
      _errorMessage = null;
    });
  }

  Future<void> _disposeController() async {
    final old = _controller;
    _controller = null;
    await old?.dispose();
  }

  // ── Camera actions ─────────────────────────────────────────────────────────

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture ||
        _isBusy) return;

    setState(() => _isBusy = true);

    try {
      HapticFeedback.mediumImpact();
      final file = await controller.takePicture();
      if (!mounted) return;

      // TODO(post-flow): navigate to the post-editor and pass file.path.
      // For now show a simple confirmation so the tester can verify capture.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ảnh đã chụp!\n${file.path}',
            style: GoogleFonts.inter(fontSize: 12),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể chụp ảnh: $e', style: GoogleFonts.inter()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _isBusy) return;

    setState(() => _isBusy = true);
    try {
      final nextIndex = (_activeCameraIndex + 1) % _cameras.length;
      await _initController(nextIndex);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: ImageSource.gallery);
      if (!mounted) return;

      if (file != null) {
        // TODO(post-flow): pass file.path into the post-editor.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Ảnh đã chọn!\n${file.path}',
              style: GoogleFonts.inter(fontSize: 12),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể mở thư viện: $e', style: GoogleFonts.inter()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Read `from` in build — needs context, and GoRouter provides it here.
    final from = GoRouterState.of(context).uri.queryParameters['from'] ??
        AppRoutes.mainHome;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(from);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              // ── Top bar ────────────────────────────────────────────────────
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => context.go(from),
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white, size: 28),
                    ),
                    Text('Đăng bài', style: _CS.title),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.settings_outlined,
                          color: Colors.white, size: 24),
                    ),
                  ],
                ),
              ),

              // ── Preview area ───────────────────────────────────────────────
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: _buildPreviewContent(),
                ),
              ),

              // ── Bottom bar ─────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Gallery
                    _OptionButton(
                      icon: Icons.photo_library_outlined,
                      label: 'Thư viện',
                      onTap: _pickFromGallery,
                    ),

                    // Shutter
                    GestureDetector(
                      onTap: _takePicture,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _isBusy
                                ? Colors.white54
                                : Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),

                    // Flip
                    _OptionButton(
                      icon: Icons.flip_camera_ios_outlined,
                      label: 'Lật',
                      onTap: _flipCamera,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Preview content: switches between live feed, placeholder, and error ──

  Widget _buildPreviewContent() {
    final controller = _controller;

    // Live preview is ready.
    if (_permission == _CameraPermission.granted &&
        controller != null &&
        controller.value.isInitialized) {
      return _LivePreview(controller: controller);
    }

    // Permission denied / permanently denied.
    if (_permission == _CameraPermission.denied ||
        _permission == _CameraPermission.permanentlyDenied) {
      return _PermissionDeniedPlaceholder(
        permanent: _permission == _CameraPermission.permanentlyDenied,
        onRetry: () {
          if (_permission == _CameraPermission.permanentlyDenied) {
            openAppSettings();
          } else {
            _requestAndInit();
          }
        },
      );
    }

    // Error state.
    if (_errorMessage != null) {
      return _ErrorPlaceholder(message: _errorMessage!);
    }

    // Loading / unknown (initialising).
    return const _LoadingPlaceholder();
  }
}

// ─── Live camera preview (fills the container via cover strategy) ─────────────

class _LivePreview extends StatelessWidget {
  final CameraController controller;

  const _LivePreview({required this.controller});

  @override
  Widget build(BuildContext context) {
    // previewSize is always in landscape orientation from the sensor,
    // e.g. Size(1920, 1080) where width > height.
    //
    // In portrait mode we must swap W/H so the SizedBox is taller than it is
    // wide: SizedBox(width: previewSize.height, height: previewSize.width).
    // Getting this backwards (using width/height directly) makes the SizedBox
    // landscape-shaped, forcing FittedBox to scale it WAY up to fill the tall
    // portrait box — that is exactly the "over-zoomed" bug being fixed here.
    //
    // FittedBox(BoxFit.cover) then scales this portrait-shaped SizedBox to
    // cover the container with minimal natural crop and no distortion.
    final previewSize = controller.value.previewSize;

    // Fallback dimensions if previewSize is unexpectedly null (should not
    // happen when isInitialized is true, but guards against edge cases).
    final previewW = previewSize?.height ?? 1080.0; // sensor landscape width  → portrait box width
    final previewH = previewSize?.width ?? 1920.0;  // sensor landscape height → portrait box height

    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: previewW,
        height: previewH,
        child: CameraPreview(controller),
      ),
    );
  }
}

// ─── Placeholder widgets ──────────────────────────────────────────────────────

class _LoadingPlaceholder extends StatelessWidget {
  const _LoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white30, width: 1.5),
            ),
            child: const Center(
              child: SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  color: Colors.white54,
                  strokeWidth: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Đang khởi động camera...', style: _CS.placeholder),
        ],
      ),
    );
  }
}

class _PermissionDeniedPlaceholder extends StatelessWidget {
  final bool permanent;
  final VoidCallback onRetry;

  const _PermissionDeniedPlaceholder({
    required this.permanent,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 1.5),
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white54,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text('Camera chưa được kết nối', style: _CS.placeholder),
            const SizedBox(height: 8),
            Text(
              permanent
                  ? 'Quyền camera bị từ chối vĩnh viễn.\nVào Cài đặt để cấp quyền.'
                  : 'Cần quyền truy cập camera để chụp ảnh.',
              style: _CS.placeholderDenied,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  permanent ? 'Mở Cài đặt' : 'Cấp quyền',
                  style: _CS.settingsButton,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorPlaceholder extends StatelessWidget {
  final String message;

  const _ErrorPlaceholder({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 1.5),
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white54,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text('Camera chưa được kết nối', style: _CS.placeholder),
            const SizedBox(height: 8),
            Text(
              message,
              style: _CS.placeholderDenied,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Option Button (Thư viện / Lật) ──────────────────────────────────────────

class _OptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OptionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 28),
          const SizedBox(height: 4),
          Text(label, style: _CS.buttonLabel),
        ],
      ),
    );
  }
}
