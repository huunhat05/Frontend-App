import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/meal_entry.dart';
import '../../theme/app_colors.dart';

// Token màu, kiểu chữ và widget nhỏ dùng chung cho các thẻ của trang chủ.

const kInk = AppColors.ink;
const kMuted = AppColors.textSecondary;
const kFaint = AppColors.textHint;
const kViolet = AppColors.gradientEnd;
const kGreen = AppColors.success;
const kDeepOrange = AppColors.deepOrange;

/// Chữ phụ trên nền lavender — tương phản ≥ 4.5:1 (kMuted chỉ ~4.3).
const kSubtle = AppColors.textSubtle;

/// Đỏ hồng đậm cho trạng thái vượt mục tiêu (luôn đi kèm chữ).
const kOver = AppColors.rose700;

/// Khoảng cách dọc giữa các thẻ của trang chủ.
const kHomeGap = SizedBox(height: 24);

const kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.violet400, AppColors.indigo400],
);

/// Gradient nút chính (chụp bữa ăn, lưu, chấm tuần đã ghi).
const kBrandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.gradientEnd, AppColors.pink600],
);

// Cached text styles — GoogleFonts chỉ resolve một lần cho cả process.
abstract final class HS {
  static final pill = GoogleFonts.balooBhai2(
    fontSize: 12,
    color: Colors.black87,
    height: 1,
    fontWeight: FontWeight.w600,
  );
  static final greeting = GoogleFonts.baloo2(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: kInk,
    height: 1.15,
  );
  static final greetingSub = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: kMuted,
    height: 1.4,
  );
  static final cardTitle = GoogleFonts.baloo2(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: kInk,
    height: 1.2,
  );
  static final label = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: kMuted,
  );
  static final body = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: kMuted,
    height: 1.4,
  );
  static final bigNumber = GoogleFonts.baloo2(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: kInk,
    height: 1.05,
  );
  static final small = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    color: kMuted,
  );
  static final link = GoogleFonts.inter(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: kViolet,
  );
  static final eyebrow = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: kSubtle,
    letterSpacing: 0.3,
  );
  static final missionTitle = GoogleFonts.inter(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    color: kInk,
  );
  static final badgeTitle = GoogleFonts.inter(
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: kInk,
    height: 1.2,
  );
  static final baloo = GoogleFonts.baloo2(
    fontWeight: FontWeight.w700,
    color: kInk,
  );
  static final inter = GoogleFonts.inter(color: kInk);
}

/// 1280 → "1.280" (dấu chấm ngăn nghìn kiểu Việt Nam).
String fmtInt(num v) {
  final s = v.round().abs().toString();
  final buf = StringBuffer(v.round() < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

const kMealLabel = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

const kMealShort = {
  MealType.breakfast: 'Sáng',
  MealType.lunch: 'Trưa',
  MealType.dinner: 'Tối',
  MealType.snack: 'Phụ',
};

/// Màu theo bữa — chỉ dùng cho chip icon nền nhạt.
const kMealColor = {
  MealType.breakfast: AppColors.sky600,
  MealType.lunch: AppColors.amber600,
  MealType.dinner: AppColors.purple600,
  MealType.snack: AppColors.emerald600,
};

const kMealIcon = {
  MealType.breakfast: Icons.wb_twilight_rounded,
  MealType.lunch: Icons.wb_sunny_rounded,
  MealType.dinner: Icons.nightlight_round,
  MealType.snack: Icons.cookie_rounded,
};

/// Thanh tiến độ bo tròn, có animation khi giá trị đổi.
class HomeBar extends StatelessWidget {
  final double ratio;
  final double height;
  final Gradient? gradient;
  final Color? color;

  const HomeBar({
    super.key,
    required this.ratio,
    this.height = 6,
    this.gradient,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height);
    return ClipRRect(
      borderRadius: r,
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.secondaryA12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0).toDouble()),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: gradient,
                    color: gradient == null ? color : null,
                    borderRadius: r,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon tròn nhỏ cạnh tiêu đề thẻ.
class HomeCardIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  const HomeCardIcon({super.key, required this.icon, this.color = kViolet});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

/// Nút chữ dạng link "Xem chi tiết ›" — vùng chạm cao 44.
class HomeLinkButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool chevron;

  const HomeLinkButton({
    super.key,
    required this.label,
    required this.onTap,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 0, chevron ? 6 : 12, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: HS.link),
                if (chevron)
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: kViolet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Khối xám nhấp nháy thay chỗ nội dung khi đang tải.
class HomeSkel extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const HomeSkel({super.key, this.width, required this.height, this.radius = 12});

  @override
  State<HomeSkel> createState() => _HomeSkelState();
}

class _HomeSkelState extends State<HomeSkel>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Người dùng giảm chuyển động → khối tĩnh.
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.55)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: AppColors.skeleton,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}
