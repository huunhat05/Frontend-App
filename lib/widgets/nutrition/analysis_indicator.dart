import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/analysis_job_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/picked_image.dart';
import '../app_toast.dart';

const _kInk = AppColors.ink;
const _kMuted = AppColors.textSecondary;

const _kCopy = <AnalysisStatus, (String, String)>{
  AnalysisStatus.analyzing:
      ('AI đang phân tích món ăn…', 'Bạn cứ dùng app, xong sẽ báo'),
  AnalysisStatus.success: ('Đã phân tích xong', 'Chạm để xem và lưu bữa ăn'),
  AnalysisStatus.noFood: ('Không nhận ra món ăn', 'Chạm để xem chi tiết'),
  AnalysisStatus.error: ('Phân tích chưa thành công', 'Chạm để thử lại'),
};

/// Pill nổi báo tiến độ phân tích ảnh chạy nền khi user đang ở màn khác:
/// đang chạy → "AI đang phân tích…"; xong → "Đã phân tích xong" (+ toast một
/// lần). Chạm để mở màn kết quả. Gắn trong [MainShell] nên tự bị che khi màn
/// camera/kết quả (route đẩy lên trên shell) đang mở.
class AnalysisIndicator extends ConsumerWidget {
  const AnalysisIndicator({super.key, this.showPill = true});

  /// Tab AI Coach: ô nhập tin nhắn nằm đúng chỗ pill → ẩn pill, chỉ giữ toast.
  final bool showPill;

  /// Chiều cao thanh nav dưới (thân + gờ + lề) để pill nằm phía trên nó.
  static const _navClearance = 118.0;

  void _announce(BuildContext context, WidgetRef ref, AnalysisJob? prev,
      AnalysisJob? next) {
    if (next == null || next.status == AnalysisStatus.analyzing) return;
    // Chỉ báo một lần, đúng lúc job vừa chuyển từ đang chạy sang xong.
    final justFinished =
        prev == null || prev.id != next.id || prev.status != next.status;
    if (!justFinished) return;
    if (ref.read(analysisJobProvider.notifier).resultScreenOpen) return;
    if (next.status == AnalysisStatus.success) {
      AppToast.success(context, AppMessages.analysisDone);
    } else if (next.status == AnalysisStatus.error) {
      AppToast.error(context, AppMessages.analysisFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AnalysisJob?>(
      analysisJobProvider,
      (prev, next) => _announce(context, ref, prev, next),
    );
    final job = ref.watch(analysisJobProvider);
    final visible = showPill &&
        job != null &&
        (job.status == AnalysisStatus.analyzing || !job.seen);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom + _navClearance;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 260),
        reverseDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 150),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: reduceMotion
              ? child
              : SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
        ),
        child: visible
            ? _Pill(key: const ValueKey('analysis-pill'), job: job)
            : const SizedBox.shrink(key: ValueKey('analysis-pill-hidden')),
      ),
    );
  }
}

class _Pill extends ConsumerWidget {
  final AnalysisJob job;
  const _Pill({super.key, required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, subtitle) = _kCopy[job.status]!;
    final analyzing = job.status == AnalysisStatus.analyzing;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // heightFactor: 1 → chỉ rộng ra, cao vừa pill (không chiếm cả màn).
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
            decoration: BoxDecoration(
              color: AppColors.whiteA97,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.analysisBorder),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.violet900A18,
                  offset: Offset(0, 10),
                  blurRadius: 28,
                  spreadRadius: -4,
                ),
                BoxShadow(
                  color: AppColors.violet900A08,
                  offset: Offset(0, 2),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    liveRegion: true,
                    label: '$title. $subtitle',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      // Mở màn kết quả: không truyền ảnh → màn lấy từ job nền.
                      onTap: () => context.push(AppRoutes.mainNutrition),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          children: [
                            _Thumb(
                              job: job,
                              staticIcon: reduceMotion,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: _kInk,
                                    ),
                                  ),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: _kMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 22,
                              color: AppColors.gradientEnd,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!analyzing)
                  // Vùng chạm 44x44 cho nút ẩn.
                  Semantics(
                    button: true,
                    label: 'Ẩn thông báo',
                    excludeSemantics: true,
                    child: InkResponse(
                      radius: 22,
                      onTap: () =>
                          ref.read(analysisJobProvider.notifier).markSeen(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textHint,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ảnh thu nhỏ 44x44 + lớp phủ trạng thái (xoay / dấu tick / chấm than).
class _Thumb extends StatelessWidget {
  final AnalysisJob job;
  final bool staticIcon;
  const _Thumb({required this.job, required this.staticIcon});

  @override
  Widget build(BuildContext context) {
    final overlay = switch (job.status) {
      AnalysisStatus.analyzing => AppColors.plumInkA45,
      AnalysisStatus.success => AppColors.green600A55,
      _ => AppColors.errorInkA50,
    };
    final Widget mark = switch (job.status) {
      AnalysisStatus.analyzing => staticIcon
          ? const Icon(Icons.hourglass_top_rounded,
              size: 20, color: Colors.white)
          : const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
      AnalysisStatus.success =>
        const Icon(Icons.check_rounded, size: 22, color: Colors.white),
      _ => const Icon(Icons.priority_high_rounded,
          size: 22, color: Colors.white),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          fit: StackFit.expand,
          children: [
            pickedImage(
              job.imagePath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: AppColors.lavenderFill),
            ),
            ColoredBox(color: overlay),
            Center(child: mark),
          ],
        ),
      ),
    );
  }
}
