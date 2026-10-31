import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../constants/app_messages.dart';
import '../../navigation/navigation_types.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_logger.dart';
import '../../utils/picked_image.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

import '../../widgets/camera/camera_controls.dart';
import '../../widgets/camera/camera_overlay.dart';
import '../../widgets/camera/camera_placeholders.dart';
import '../../widgets/camera/camera_style.dart';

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
                    Text('Snaf', style: CameraText.title),
                    // Lượt chụp AI còn lại (chỉ gói Free) ở góc trái
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: CameraPhotoQuotaChip(),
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
                            child: CameraCornerBracketOverlay(),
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
                          CameraReviewActionButton(
                            icon: Icons.close_rounded,
                            primary: false,
                            onTap: _discardReview,
                          ),
                          CameraReviewActionButton(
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
                          CameraOptionButton(
                            icon: Icons.photo_library_rounded,
                            onTap: _pickFromGallery,
                          ),

                          // Shutter (nút chụp lớn hơn với vòng viền gradient)
                          CameraShutterButton(
                            isBusy: _isBusy,
                            onTap: _takePicture,
                          ),

                          // Lật/quay camera trước-sau
                          CameraOptionButton(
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
      return CameraLivePreview(controller: controller);
    }

    // Permission denied / permanently denied.
    if (_permission == _CameraPermission.denied ||
        _permission == _CameraPermission.permanentlyDenied) {
      return CameraPermissionDeniedPlaceholder(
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
      return CameraErrorPlaceholder(
        message: _errorMessage!,
        onRetry: () {
          setState(() => _errorMessage = null);
          _initController(_activeCameraIndex, force: true);
        },
      );
    }

    // Loading / unknown (initialising).
    return const CameraLoadingPlaceholder();
  }
}
