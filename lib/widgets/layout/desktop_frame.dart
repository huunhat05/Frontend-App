import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../navigation/navigation_types.dart';
import '../../theme/app_colors.dart';
import '../../utils/responsive.dart';
import '../nav_bar/side_nav_bar.dart';

/// Bọc các màn NGOÀI shell (camera, kết quả phân tích, Pro, sửa hồ sơ...) để
/// trên màn rộng chúng vẫn có thanh bên như các tab chính — mở một trang con
/// trên web không còn "nhảy" sang bố cục toàn màn kiểu điện thoại.
///
/// Mobile: trả nguyên [child], không đổi gì.
class DesktopFrame extends StatelessWidget {
  /// Mục đang sáng trên thanh bên, cùng quy ước chỉ số với [SideNavBar]
  /// (0=home 1=stats 2=camera 3=coach 4=profile); -1 = không mục nào.
  final int navIndex;
  final Widget child;

  const DesktopFrame({super.key, required this.child, this.navIndex = -1});

  static const _routes = <String>[
    AppRoutes.mainHome,
    AppRoutes.mainStats,
    AppRoutes.mainCamera,
    AppRoutes.mainMessages,
    AppRoutes.mainProfile,
  ];

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return child;
    return Material(
      color: Colors.white,
      child: Row(
        children: [
          SideNavBar(
            currentIndex: navIndex,
            extended: context.isDesktop,
            onTap: (i) {
              // Đang ở chính màn chụp thì bấm "Chụp món ăn" không làm gì.
              if (i == navIndex && i == 2) return;
              context.go(_routes[i]);
            },
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Tiêu đề trang cho bố cục PC: thay app bar kiểu điện thoại bằng một dòng
/// tiêu đề lớn + mô tả, hành động nằm bên phải.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.padding = EdgeInsets.zero,
  });

  static final _title = GoogleFonts.baloo2(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.15,
  );
  static final _subtitle = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: _subtitle),
                ],
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 10), a],
        ],
      ),
    );
  }
}
