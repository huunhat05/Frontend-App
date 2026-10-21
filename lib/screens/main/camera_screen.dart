import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../navigation/navigation_types.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../utils/picked_image.dart';
import '../../utils/responsive.dart';
import '../../widgets/layout/desktop_frame.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_toast.dart';

// ─── Màu pastel cục bộ cho mockup sáng ───────────────────────────────────────

const _kPastelStart = Color(0xFFA78BFA); // tím nhạt
const _kPastelMid   = Color(0xFF818CF8); // tím-xanh
const _kPastelEnd   = Color(0xFFF0ABFC); // hồng nhạt

const _kPastelGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kPastelStart, _kPastelMid, _kPastelEnd],
);

// ─── Text styles (nền sáng) ───────────────────────────────────────────────────

class _CS {
  static final title = GoogleFonts.inter(
    color: const Color(0xFF1F2937),
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  static final placeholder = GoogleFonts.inter(
    color: const Color(0xFF6B7280),
    fontSize: 14,
  );
  static final placeholderDenied = GoogleFonts.inter(
    color: const Color(0xFF6B7280),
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

  // Web: lý do không mở được camera live (null = bình thường / đang khởi động).
  // Khác null → hiện placeholder tải ảnh lên kèm thông báo này.
  String? _webFallbackMessage;

  // Ảnh đang xem lại (null = đang ở chế độ camera live).
  XFile? _reviewImage;

  // Web trên PC: mở trang là ô tải ảnh, KHÔNG tự xin quyền webcam (ít ai chụp
  // món ăn bằng webcam). Người dùng bấm "Dùng webcam" mới khởi động camera.
  bool _uploadFirst = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Kick off permission + init on first frame so context is available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (kIsWeb && context.isDesktop) {
        setState(() => _uploadFirst = true);
      } else {
        _requestAndInit();
      }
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
    if (kIsWeb) {
      // Web: 'inactive' bắn khi chuyển tab / mở hộp thoại chọn ảnh — không
      // giải phóng camera (tránh preview đen). Chỉ khởi động lại khi quay lại
      // nếu controller đã bị mất hoặc stream không còn hoạt động.
      if (state == AppLifecycleState.resumed &&
          !_uploadFirst &&
          _webFallbackMessage == null &&
          _reviewImage == null &&
          mounted) {
        final c = _controller;
        if (c == null || !c.value.isInitialized || c.value.hasError) {
          _initController(_activeCameraIndex);
        }
      }
      return;
    }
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
    // Web: permission_handler không hỗ trợ → để trình duyệt tự hỏi quyền khi
    // controller.initialize(). Cần HTTPS (secure context), nếu không thì
    // fallback sang chế độ tải ảnh lên (image_picker).
    if (kIsWeb) {
      final host = Uri.base.host;
      final secure = Uri.base.scheme == 'https' ||
          host == 'localhost' ||
          host == '127.0.0.1';
      if (!secure) {
        setState(() => _webFallbackMessage =
            'Trình duyệt chỉ cho dùng camera trên kết nối HTTPS. Hãy tải ảnh lên.');
        return;
      }
      setState(() => _permission = _CameraPermission.granted);
      await _initController(_activeCameraIndex);
      return;
    }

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
        if (kIsWeb) {
          setState(() => _webFallbackMessage = _webCameraErrorMessage(e));
          return;
        }
        setState(() => _errorMessage = 'Không tìm thấy camera: $e');
        return;
      }
      // Web: ưu tiên camera sau, không có thì lấy camera đầu tiên.
      if (kIsWeb && _cameras.isNotEmpty) {
        final back = _cameras.indexWhere(
            (c) => c.lensDirection == CameraLensDirection.back);
        cameraIndex = back >= 0 ? back : 0;
      }
    }

    if (_cameras.isEmpty) {
      if (!mounted) return;
      if (kIsWeb) {
        setState(() =>
            _webFallbackMessage = 'Không tìm thấy camera. Hãy tải ảnh lên.');
        return;
      }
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
      if (kIsWeb) {
        setState(() => _webFallbackMessage = _webCameraErrorMessage(first));
        return;
      }
      // Mobile: lỗi thoáng qua (activity vừa quay lại từ hộp thoại quyền /
      // camera chưa kịp nhả) → chờ một nhịp rồi thử lại 1 lần trước khi báo.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      controller = newController();
      try {
        await controller.initialize();
      } catch (e) {
        debugPrint('Camera init failed: $e');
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
    if (!kIsWeb &&
        (lifecycle == AppLifecycleState.paused ||
            lifecycle == AppLifecycleState.hidden ||
            lifecycle == AppLifecycleState.detached)) {
      await controller.dispose().catchError((_) {});
      return;
    }

    setState(() {
      _webFallbackMessage = null;
      _controller = controller;
      _activeCameraIndex = index;
      _errorMessage = null;
    });
  }

  /// Dịch lỗi camera trên web thành thông báo tiếng Việt ngắn gọn.
  String _webCameraErrorMessage(Object e) {
    final raw = e is CameraException ? '${e.code} ${e.description}' : '$e';
    final t = raw.toLowerCase();
    if (t.contains('denied') ||
        t.contains('notallowed') ||
        t.contains('permission')) {
      return 'Bạn chưa cấp quyền camera cho trình duyệt. Hãy cho phép camera '
          'hoặc tải ảnh lên.';
    }
    if (t.contains('notfound') || t.contains('no camera')) {
      return 'Không tìm thấy camera. Hãy tải ảnh lên.';
    }
    if (t.contains('notreadable') || t.contains('inuse')) {
      return 'Camera đang được ứng dụng khác sử dụng. Hãy tải ảnh lên.';
    }
    if (t.contains('secure') || t.contains('https')) {
      return 'Trình duyệt chỉ cho dùng camera trên kết nối HTTPS. Hãy tải ảnh lên.';
    }
    return 'Không thể mở camera. Hãy tải ảnh lên.';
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
    } catch (e) {
      debugPrint('takePicture failed: $e');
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
      // Thu nhỏ ngay lúc chọn: web không qua compressImageForUpload nên ảnh
      // gốc 12MP (3-10MB) sẽ bị upload nguyên → chậm/timeout trên 4G.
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
    } catch (e) {
      debugPrint('pickImage failed: $e');
      if (!mounted) return;
      AppToast.error(context, 'Không mở được thư viện ảnh, vui lòng thử lại.');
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
      child: context.isDesktop ? _buildDesktop() : Scaffold(
        // Nền sáng theo mockup mới
        backgroundColor: const Color(0xFFF7F7F8),
        body: SafeArea(
          child: MaxWidthBox(
            maxWidth: 640,
            alignment: Alignment.center,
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
                          iconColor: const Color(0xFF1F2937),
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
                          color: const Color(0xFFEDEDF0),
                        ),
                        // Nội dung: ảnh review (nếu có) hoặc live camera preview
                        _reviewImage != null
                            ? pickedImage(
                                _reviewImage!.path,
                                fit: kIsWeb ? BoxFit.contain : BoxFit.cover,
                              )
                            : _buildPreviewContent(),
                        // Overlay 4 góc khung — chỉ hiện khi đang ở chế độ live
                        if (_reviewImage == null &&
                            !(kIsWeb && _webFallbackMessage != null))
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
                    // Web fallback (không mở được camera): chỉ có nút chọn ảnh từ máy
                    : (kIsWeb && _webFallbackMessage != null)
                        ? Center(
                            child: _WebPickButton(
                              isBusy: _isBusy,
                              onTap: _pickFromGallery,
                            ),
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
      ),
    );
  }

  // ── Bố cục PC ──────────────────────────────────────────────────────────────
  //
  // Trang web thường: tiêu đề + một khung lớn ở giữa. Mặc định là ô tải ảnh;
  // webcam là lựa chọn phụ. Nút dùng nhãn chữ thay cho nút tròn chỉ có icon.

  void _startWebcam() {
    setState(() => _uploadFirst = false);
    _requestAndInit();
  }

  Widget _buildDesktop() {
    final reviewing = _reviewImage != null;
    final showUpload =
        !reviewing && (_uploadFirst || (kIsWeb && _webFallbackMessage != null));

    final Widget stage;
    if (reviewing) {
      stage = pickedImage(_reviewImage!.path, fit: BoxFit.contain);
    } else if (showUpload) {
      stage = _DesktopUploadPanel(
        message: _webFallbackMessage,
        busy: _isBusy,
        onPick: _pickFromGallery,
        onUseWebcam: _uploadFirst ? _startWebcam : null,
      );
    } else {
      stage = Stack(
        fit: StackFit.expand,
        children: [
          _buildPreviewContent(),
          const IgnorePointer(child: _CornerBracketOverlay()),
        ],
      );
    }

    final Widget actions;
    if (reviewing) {
      actions = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          NeuButton(
            onPressed: _isBusy ? null : _discardReview,
            tone: NeuTones.secondaryButton,
            height: 52,
            width: 190,
            child: Text('Chọn ảnh khác', style: NeuText.button16Ink),
          ),
          const SizedBox(width: 16),
          NeuButton(
            onPressed: _confirmReview,
            tone: NeuTones.violet,
            height: 52,
            width: 250,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 20, color: NeuTones.violet.onColor),
                const SizedBox(width: 8),
                Text('Phân tích món ăn', style: NeuText.button16Ink),
              ],
            ),
          ),
        ],
      );
    } else if (showUpload) {
      actions = const SizedBox.shrink();
    } else {
      actions = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _OptionButton(
            icon: Icons.photo_library_rounded,
            onTap: _pickFromGallery,
          ),
          const SizedBox(width: 56),
          _ShutterButton(isBusy: _isBusy, onTap: _takePicture),
          const SizedBox(width: 56),
          _OptionButton(
            icon: Icons.cameraswitch_rounded,
            onTap: _flipCamera,
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const PageHeader(
              title: 'Chụp món ăn',
              subtitle:
                  'Tải ảnh món ăn lên, AI sẽ ước tính calo và các chất dinh dưỡng.',
              actions: [_PhotoQuotaChip()],
              padding: EdgeInsets.fromLTRB(32, 28, 32, 20),
            ),
            Expanded(
              child: MaxWidthBox(
                maxWidth: 900,
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(NeuRadius.card),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: NeuTones.mainWhite.base),
                        stage,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: showUpload ? 16 : 24),
              child: actions,
            ),
          ],
        ),
      ),
    );
  }

  // ── Preview content: switches between live feed, placeholder, and error ──

  Widget _buildPreviewContent() {
    // Web: camera lỗi / bị từ chối → mời user chọn ảnh từ máy.
    if (kIsWeb && _webFallbackMessage != null) {
      return _WebUploadPlaceholder(
        onPick: _pickFromGallery,
        message: _webFallbackMessage,
      );
    }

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
    // Web: previewSize là kích thước thật của video (đã đúng hướng) → không
    // hoán đổi W/H; FittedBox cover sẽ phủ đầy khung mà không méo hình.
    final previewW = kIsWeb
        ? (previewSize?.width ?? 1080.0)
        : (previewSize?.height ?? 1080.0); // sensor landscape width  → portrait box width
    final previewH = kIsWeb
        ? (previewSize?.height ?? 1920.0)
        : (previewSize?.width ?? 1920.0);  // sensor landscape height → portrait box height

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
                  color: Color(0xFF818CF8),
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

// ─── Web: thay live camera bằng chọn ảnh từ máy ──────────────────────────────

class _WebUploadPlaceholder extends StatelessWidget {
  final VoidCallback onPick;
  final String? message;

  const _WebUploadPlaceholder({required this.onPick, this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: NeuCard(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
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
                  Icons.upload_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Text('Tải ảnh món ăn lên', style: _CS.placeholder),
              const SizedBox(height: 8),
              Text(
                message ??
                    'Chọn một ảnh món ăn từ máy tính hoặc thiết bị của bạn để AI phân tích dinh dưỡng.',
                style: _CS.placeholderDenied,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              NeuIconButton(
                icon: Icons.photo_library_rounded,
                size: 56,
                iconSize: 26,
                iconColor: Colors.white,
                tone: NeuTones.violet,
                onPressed: onPick,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// PC: ô tải ảnh chiếm cả khung — nút chính có nhãn, webcam là lựa chọn phụ.
class _DesktopUploadPanel extends StatelessWidget {
  final String? message;
  final bool busy;
  final VoidCallback onPick;

  /// null = không mời dùng webcam nữa (đã thử và không mở được).
  final VoidCallback? onUseWebcam;

  const _DesktopUploadPanel({
    required this.message,
    required this.busy,
    required this.onPick,
    required this.onUseWebcam,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _kPastelGradient,
                ),
                child: const Icon(Icons.add_photo_alternate_rounded,
                    color: Colors.white, size: 44),
              ),
              const SizedBox(height: 20),
              Text(
                'Chọn ảnh món ăn',
                textAlign: TextAlign.center,
                style: GoogleFonts.baloo2(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F2937),
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message ??
                    'Ảnh JPG hoặc PNG chụp rõ món ăn, đủ sáng và thấy trọn đĩa '
                        'sẽ cho kết quả chính xác hơn.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              NeuButton(
                onPressed: busy ? null : onPick,
                tone: NeuTones.violet,
                height: 52,
                width: 240,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.upload_rounded,
                        size: 20, color: NeuTones.violet.onColor),
                    const SizedBox(width: 8),
                    Text('Chọn ảnh từ máy', style: NeuText.button16Ink),
                  ],
                ),
              ),
              if (onUseWebcam != null) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: busy ? null : onUseWebcam,
                  icon: const Icon(Icons.videocam_outlined, size: 18),
                  label: Text(
                    'Dùng webcam',
                    style: GoogleFonts.inter(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF6D28D9),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WebPickButton extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onTap;

  const _WebPickButton({required this.isBusy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isBusy ? 0.5 : 1.0,
      child: NeuIconButton(
        icon: Icons.photo_library_rounded,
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
      iconColor: primary ? Colors.white : const Color(0xFF1F2937),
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
                size: 15, color: out ? const Color(0xFFB91C1C) : const Color(0xFF7C3AED)),
            const SizedBox(width: 6),
            Text(
              '${q.remaining}/${q.limit} lượt AI',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: out ? const Color(0xFFB91C1C) : const Color(0xFF1F2937),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
