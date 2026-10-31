import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'camera_style.dart';

// ─── Live camera preview (fills the container via cover strategy) ─────────────

class CameraLivePreview extends StatelessWidget {
  final CameraController controller;

  const CameraLivePreview({super.key, required this.controller});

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

class CameraLoadingPlaceholder extends StatelessWidget {
  const CameraLoadingPlaceholder({super.key});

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
              gradient: CameraStyle.pastelGradient,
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
          Text('Đang khởi động camera...', style: CameraText.placeholder),
        ],
      ),
    );
  }
}

class CameraPermissionDeniedPlaceholder extends StatelessWidget {
  final bool permanent;
  final VoidCallback onRetry;

  const CameraPermissionDeniedPlaceholder({
    super.key,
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
                gradient: CameraStyle.pastelGradient,
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text('Camera chưa được kết nối', style: CameraText.placeholder),
            const SizedBox(height: 8),
            Text(
              permanent
                  ? 'Quyền camera bị từ chối vĩnh viễn.\nVào Cài đặt để cấp quyền.'
                  : 'Cần quyền truy cập camera để chụp ảnh.',
              style: CameraText.placeholderDenied,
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
                style: CameraText.settingsButton,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class CameraErrorPlaceholder extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const CameraErrorPlaceholder({super.key, required this.message, required this.onRetry});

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
                  gradient: CameraStyle.pastelGradient,
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Text('Camera chưa được kết nối', style: CameraText.placeholder),
              const SizedBox(height: 8),
              Text(
                message,
                style: CameraText.placeholderDenied,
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
