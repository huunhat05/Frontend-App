import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../providers/home_provider.dart';
import '../../widgets/home/home_style.dart';
import '../../widgets/home/home_content.dart';
import '../../widgets/home/home_header.dart';
import '../../widgets/home/home_states.dart';

// ─── Trang chủ ────────────────────────────────────────────────────────────────
// Thứ bậc: "hôm nay mình thế nào & làm gì tiếp" (hero calo + macro → bữa tiếp
// theo, dòng thời gian, chụp/gợi ý) → ghi nhanh món quen → chất lượng hôm nay
// → nhiệm vụ → nhận xét AI Coach → chuỗi tuần / cân nặng / tổng kết tuần →
// thành tích. Dữ liệu: GET /home + /nutrition (hôm nay) + /nutrition/month
// (tháng này & trước) + /meals/frequent.

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) {
    ref.invalidate(homeDayMapProvider);
    return ref.refresh(homeSummaryProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(homeSummaryProvider);
    // Đang tải lại (sau khi thêm món...) vẫn giữ dữ liệu cũ, không nhấp nháy.
    final summary = async.valueOrNull;

    final Widget content;
    if (summary == null && async.hasError) {
      final e = async.error;
      content = HomeError(
        message: e is ApiException
            ? e.friendlyMessage
            : AppMessages.loadDataFailed,
        onRetry: () => ref.invalidate(homeSummaryProvider),
      );
    } else if (summary == null) {
      // Chưa có dữ liệu → skeleton cùng khung layout.
      content = const HomeSkeleton();
    } else {
      content = HomeContent(summary: summary);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: RefreshIndicator(
        color: kViolet,
        onRefresh: () => _refresh(ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            HomeAppBar(streak: summary?.streak, points: summary?.points),
            SliverToBoxAdapter(child: content),
            // Chừa chỗ cho thanh nav đáy (+6 độ dày neu).
            const SliverPadding(
              padding: EdgeInsets.only(bottom: 116),
            ),
          ],
        ),
      ),
    );
  }
}
