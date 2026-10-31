import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../constants/app_messages.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../utils/app_logger.dart';
import '../../utils/picked_image.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

// ─── Màu pastel cục bộ cho mockup sáng ───────────────────────────────────────

const _kPastelStart = AppColors.violet400; // tím nhạt
const _kPastelMid   = AppColors.indigo400; // tím-xanh
const _kPastelEnd   = AppColors.fuchsia300; // hồng nhạt

const _kPastelGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kPastelStart, _kPastelMid, _kPastelEnd],
);

// ─── Text styles (nền sáng) ───────────────────────────────────────────────────

class _CS {
  static final title = GoogleFonts.inter(
    color: AppColors.ink,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static final placeholder = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 14,
  );
  static final placeholderDenied = GoogleFonts.inter(
    color: AppColors.textSecondary,
    fontSize: 13,
    height: 1.5,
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

  // Ảnh đang xem lại (null = đang ở chế độ camera live).
  XFile? _reviewImage;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Kick off permission + init on first frame so context is available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _requestAndInit();
    });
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

  // Các lần khởi động camera xếp hàng chạy lần lượt. Trước đây ngay sau khi
  // bấm "Cho phép", _requestAndInit() và sự kiện resumed (hộp thoại quyền
  // đóng lại) cùng gọi init → 2 controller khởi động song song giẫm lên nhau
  // trong plugin CameraX → "Null check operator used on a null value".
  Future<void> _initQueue = Future.value();

  Future<void> _initController(int cameraIndex, {bool force = false}) {
    final run = _initQueue.then((_) => _doInitController(cameraIndex, force));
    _initQueue = run.catchError((_) {});
    return run;
  }

  /// Camera [index] đang chạy tốt → lần init trùng (đã xếp hàng) bỏ qua.
  bool _isRunning(int index) {
    final c = _controller;
    return c != null &&
        c.value.isInitialized &&
        !c.value.hasError &&
        _activeCameraIndex == index;
  }

  Future<void> _doInitController(int cameraIndex, bool force) async {
    if (!mounted) return;
    if (!force && _cameras.isNotEmpty && _isRunning(cameraIndex)) return;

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

    CameraController newController() => CameraController(
          _cameras[index],
          ResolutionPreset.high,
          // Audio not needed for still capture.
          enableAudio: false,
          // Improve startup on some Android devices.
          imageFormatGroup: ImageFormatGroup.jpeg,
        );

    var controller = newController();
    try {
      await controller.initialize();
    } catch (first) {
      await controller.dispose().catchError((_) {});
      if (!mounted) return;
      // Lỗi thoáng qua (activity vừa quay lại từ hộp thoại quyền /
      // camera chưa kịp nhả) → chờ một nhịp rồi thử lại 1 lần trước khi báo.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      controller = newController();
      try {
        await controller.initialize();
      } catch (e, st) {
        AppLogger.error(e, st, context: 'camera.init');
        await controller.dispose().catchError((_) {});
        if (!mounted) return;
        setState(() => _errorMessage =
            'Không mở được camera. Bấm "Thử lại" hoặc chọn ảnh từ thư viện.');
        return;
      }
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }

    // App đã vào nền trong lúc khởi động → nhả camera; resumed sẽ init lại.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.detached) {
      await controller.dispose().catchError((_) {});
      return;
    }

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
        _isBusy) {
      return;
    }

    setState(() => _isBusy = true);

    try {
      HapticFeedback.mediumImpact();
      final file = await controller.takePicture();
      if (!mounted) return;

      // Chuyển sang chế độ xem lại ảnh vừa chụp.
      setState(() => _reviewImage = file);
    } catch (e, st) {
      AppLogger.error(e, st, context: 'camera.takePicture');
      if (!mounted) return;
      AppToast.error(context, 'Không chụp được ảnh, vui lòng thử lại.');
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
      // Thu nhỏ ngay lúc chọn để ảnh gốc 12MP (3-10MB) không bị xử lý nguyên.
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 82,
      );
      if (!mounted) return;

      if (file != null) {
        // Chuyển sang chế độ xem lại ảnh đã chọn từ thư viện.
        setState(() => _reviewImage = file);
      }
    } catch (e, st) {
      AppLogger.error(e, st, context: 'camera.pickImage');
      if (!mounted) return;
      AppToast.error(context, AppMessages.galleryOpenFailed);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // ── Review actions ────────────────────────────────────────────────────────

  /// Hủy ảnh đang xem, quay lại camera live.
  void _discardReview() {
    setState(() => _reviewImage = null);
  }

  /// Xác nhận ảnh → chuyển sang màn kết quả dinh dưỡng với đường dẫn ảnh.
  void _confirmReview() {
    final image = _reviewImage;
    if (image == null) {
      return;
    }
    // TODO(post-flow): có thể truyền thêm metadata khi backend sẵn sàng.
    context.push(AppRoutes.mainNutrition, extra: image.path);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Read `from` in build — needs context, and GoRouter provides it here.
    final from = GoRouterState.of(context).uri.queryParameters['from'] ??
        AppRoutes.mainHome;

    // Mở bằng push → pop về shell còn sống bên dưới; vào thẳng bằng link
    // (không có gì để pop) thì go(from) như cũ.
    void close() => context.canPop() ? context.pop() : context.go(from);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        // Nền sáng theo mockup mới
        backgroundColor: AppColors.cameraBackground,
        body: SafeArea(
          child: Column(
            children: [
              // ── Top bar ────────────────────────────────────────────────────
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Tiêu đề "Snaf" ở chính giữa
                    Text('Snaf', style: _CS.title),
                    // Lượt chụp AI còn lại (chỉ gói Free) ở góc trái
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: _PhotoQuotaChip(),
                      ),
                    ),
                    // Nút X ở góc phải
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: NeuIconButton(
                          icon: Icons.close_rounded,
                          size: 44,
                          iconSize: 24,
                          iconColor: AppColors.ink,
                          onPressed: close,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Vùng ngắm (viewfinder) ─────────────────────────────────────
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Nền sáng cho vùng preview khi chưa có camera
                        Container(
                          color: AppColors.cameraPlaceholder,
                        ),
                        // Nội dung: ảnh review (nếu có) hoặc live camera preview
                        _reviewImage != null
                            ? pickedImage(
                                _reviewImage!.path,
                                fit: BoxFit.cover,
                              )
                            : _buildPreviewContent(),
                        // Overlay 4 góc khung — chỉ hiện khi đang ở chế độ live
                        if (_reviewImage == null)
                          const IgnorePointer(
                            child: _CornerBracketOverlay(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Bottom bar ─────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                child: _reviewImage != null
                    // Chế độ review: nút X hủy và nút ✓ xác nhận
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _ReviewActionButton(
                            icon: Icons.close_rounded,
                            primary: false,
                            onTap: _discardReview,
                          ),
                          _ReviewActionButton(
                            icon: Icons.check_rounded,
                            primary: true,
                            onTap: _confirmReview,
                          ),
                        ],
                      )
                    // Chế độ live: 3 nút thư viện / shutter / lật camera
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Thư viện
                          _OptionButton(
                            icon: Icons.photo_library_rounded,
                            onTap: _pickFromGallery,
                          ),

                          // Shutter (nút chụp lớn hơn với vòng viền gradient)
                          _ShutterButton(
                            isBusy: _isBusy,
                            onTap: _takePicture,
                          ),

                          // Lật/quay camera trước-sau
                          _OptionButton(
                            icon: Icons.cameraswitch_rounded,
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
      return _ErrorPlaceholder(
        message: _errorMessage!,
        onRetry: () {
          setState(() => _errorMessage = null);
          _initController(_activeCameraIndex, force: true);
        },
      );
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
    final previewH = previewSize?.width ?? 1920.0; // sensor landscape height → portrait box height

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

// ─── Placeholder widgets (tông sáng theo mockup) ─────────────────────────────

class _LoadingPlaceholder extends StatelessWidget {
  const _LoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Vòng tròn gradient bao quanh spinner
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: _kPastelGradient,
            ),
            child: const Center(
              child: SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  // Dùng tím pastel khớp tông sáng
                  color: AppColors.indigo400,
                  strokeWidth: 2.5,
                  backgroundColor: Colors.white38,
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
    // Neu card trắng; cuộn được nếu vùng ngắm thấp (màn nhỏ).
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: NeuCard(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon camera trên nền gradient pastel
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: _kPastelGradient,
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white,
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
            // Nút cấp quyền / mở cài đặt — neu, giữ gradient pastel
            NeuButton(
              onPressed: onRetry,
              tone: NeuTones.violet,
              width: 170,
              height: 44,
              depth: NeuDepth.m,
              child: Text(
                permanent ? 'Mở Cài đặt' : 'Cấp quyền',
                style: _CS.settingsButton,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _ErrorPlaceholder extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorPlaceholder({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: NeuCard(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _kPastelGradient,
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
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
              const SizedBox(height: 16),
              NeuButton(
                onPressed: onRetry,
                tone: NeuTones.violetPink,
                width: 150,
                height: 44,
                child: Text(
                  'Thử lại',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NeuTones.violetPink.onColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Nút tùy chọn tròn (Thư viện / Flash) ────────────────────────────────────

class _OptionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _OptionButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Lệch spec (mainWhite → giữ gradient pastel tím): yêu cầu giữ tone.
    return NeuIconButton(
      icon: icon,
      size: 52,
      iconSize: 24,
      iconColor: Colors.white,
      tone: NeuTones.violet,
      onPressed: onTap,
    );
  }
}

// ─── Nút shutter lớn ở giữa bottom bar ───────────────────────────────────────

class _ShutterButton extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onTap;

  const _ShutterButton({required this.isBusy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Shutter neu tròn: lớp đáy 6, nhấn còn 2. Giữ gradient pastel
    // (lệch spec navFab xanh — yêu cầu giữ tone).
    return Opacity(
      // Làm mờ khi đang bận
      opacity: isBusy ? 0.5 : 1.0,
      child: NeuIconButton(
        icon: Icons.camera_alt_rounded,
        size: 76,
        depth: NeuDepth.l,
        iconSize: 30,
        iconColor: Colors.white,
        tone: NeuTones.violet,
        onPressed: isBusy ? null : onTap,
      ),
    );
  }
}

// ─── Nút hành động trong chế độ review (X hủy / ✓ xác nhận) ─────────────────

class _ReviewActionButton extends StatelessWidget {
  final IconData icon;

  /// true = nút xác nhận (gradient pastel, icon trắng)
  /// false = nút hủy (nền sáng, icon tối)
  final bool primary;
  final VoidCallback onTap;

  const _ReviewActionButton({
    required this.icon,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Hủy = neu trắng; xác nhận = neu gradient pastel (giữ tone).
    return NeuIconButton(
      icon: icon,
      size: 64,
      depth: NeuDepth.l,
      iconSize: 28,
      iconColor: primary ? Colors.white : AppColors.ink,
      tone: primary ? NeuTones.violet : NeuTones.mainWhite,
      onPressed: onTap,
    );
  }
}

// ─── CustomPainter: 4 góc khung chữ L bo tròn với gradient pastel ────────────

class _CornerBracketOverlay extends StatelessWidget {
  const _CornerBracketOverlay();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CornerBracketPainter(),
      size: Size.infinite,
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  static const double _armLength = 28.0; // chiều dài mỗi cạnh L
  static const double _radius    = 12.0; // bán kính bo góc
  static const double _stroke    = 4.0;  // độ dày nét
  static const double _margin    = 20.0; // lề cách mép container

  @override
  void paint(Canvas canvas, Size size) {
    // Định nghĩa 4 góc với hướng vẽ
    final corners = [
      const _CornerSpec(
        origin: Offset(_margin, _margin),
        hDir: 1.0,  // sang phải
        vDir: 1.0,  // xuống
      ),
      _CornerSpec(
        origin: Offset(size.width - _margin, _margin),
        hDir: -1.0, // sang trái
        vDir: 1.0,  // xuống
      ),
      _CornerSpec(
        origin: Offset(_margin, size.height - _margin),
        hDir: 1.0,  // sang phải
        vDir: -1.0, // lên
      ),
      _CornerSpec(
        origin: Offset(size.width - _margin, size.height - _margin),
        hDir: -1.0, // sang trái
        vDir: -1.0, // lên
      ),
    ];

    for (final corner in corners) {
      _drawCorner(canvas, size, corner);
    }
  }

  void _drawCorner(Canvas canvas, Size size, _CornerSpec c) {
    final path = Path();

    final hDir = c.hDir;
    final vDir = c.vDir;
    final o    = c.origin;

    // Đầu ngoài cánh tay ngang
    final hEnd = Offset(o.dx + hDir * _armLength, o.dy);
    // Đầu ngoài cánh tay dọc
    final vEnd = Offset(o.dx, o.dy + vDir * _armLength);

    // Điểm tiếp tuyến trên cạnh ngang (cách gốc góc _radius về phía ngoài)
    final hTan = Offset(o.dx + hDir * _radius, o.dy);
    // Điểm tiếp tuyến trên cạnh dọc
    final vTan = Offset(o.dx, o.dy + vDir * _radius);

    // Vẽ: hEnd → hTan → (bo góc qua gốc) → vTan → vEnd
    path.moveTo(hEnd.dx, hEnd.dy);
    path.lineTo(hTan.dx, hTan.dy);
    // quadraticBezierTo: điểm điều khiển = gốc góc thực (origin), đích = vTan
    path.quadraticBezierTo(o.dx, o.dy, vTan.dx, vTan.dy);
    path.lineTo(vEnd.dx, vEnd.dy);

    // Shader gradient trải trên toàn kích thước overlay
    final shaderRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..style       = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap   = StrokeCap.round
      ..shader      = _kPastelGradient.createShader(shaderRect);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─── Dữ liệu mô tả 1 góc bracket ────────────────────────────────────────────

class _CornerSpec {
  final Offset origin; // điểm góc ngoài cùng
  final double hDir;   // +1 = phải, -1 = trái
  final double vDir;   // +1 = xuống, -1 = lên

  const _CornerSpec({
    required this.origin,
    required this.hDir,
    required this.vDir,
  });
}

/// "Còn x/y lượt AI" cho gói Free — bấm để xem gói Pro. Pro thì ẩn.
class _PhotoQuotaChip extends ConsumerWidget {
  const _PhotoQuotaChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(entitlementsProvider).valueOrNull;
    if (e == null || e.isPro) return const SizedBox.shrink();
    final q = e.photoAnalysis;
    final out = q.exhausted;
    return Semantics(
      button: true,
      label: 'Còn ${q.remaining} trên ${q.limit} lượt phân tích AI hôm nay',
      child: NeuChip(
        onTap: () => showPaywall(context, out ? PaywallReason.photoLimit : PaywallReason.general),
        selected: false,
        height: 36,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(out ? Icons.lock_rounded : Icons.auto_awesome_rounded,
                size: 15, color: out ? AppColors.errorInk : AppColors.gradientEnd),
            const SizedBox(width: 6),
            Text(
              '${q.remaining}/${q.limit} lượt AI',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: out ? AppColors.errorInk : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
