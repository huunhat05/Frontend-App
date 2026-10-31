import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../providers/subscription_provider.dart';
import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import '../pro/paywall_sheet.dart';

// ─── Nút tùy chọn tròn (Thư viện / Flash) ────────────────────────────────────

class CameraOptionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const CameraOptionButton({
    super.key,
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

class CameraShutterButton extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onTap;

  const CameraShutterButton({super.key, required this.isBusy, required this.onTap});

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

class CameraReviewActionButton extends StatelessWidget {
  final IconData icon;

  /// true = nút xác nhận (gradient pastel, icon trắng)
  /// false = nút hủy (nền sáng, icon tối)
  final bool primary;
  final VoidCallback onTap;

  const CameraReviewActionButton({
    super.key,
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

/// "Còn x/y lượt AI" cho gói Free — bấm để xem gói Pro. Pro thì ẩn.
class CameraPhotoQuotaChip extends ConsumerWidget {
  const CameraPhotoQuotaChip({super.key});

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
