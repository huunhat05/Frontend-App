import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_colors.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _AppBar(),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 8),
                _SearchBar(),
                const SizedBox(height: 24),
                _SectionHeader(title: 'Nổi bật', actionLabel: 'Xem tất cả'),
                const SizedBox(height: 12),
                _FeaturedBanner(),
                const SizedBox(height: 24),
                _SectionHeader(title: 'Danh mục', actionLabel: null),
                const SizedBox(height: 12),
                _CategoryGrid(),
                const SizedBox(height: 24),
                _SectionHeader(
                    title: 'Dự án mới nhất', actionLabel: 'Xem thêm'),
                const SizedBox(height: 12),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ProjectCard(index: i),
                ),
                childCount: 5,
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }
}

class _AppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      floating: true,
      snap: true,
      titleSpacing: 20,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Xin chào,',
            style: GoogleFonts.inter(
                fontSize: 13, color: AppColors.textSecondary),
          ),
          Text(
            'Nguyễn Văn A',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
      actions: [
        Stack(
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined, size: 24),
              onPressed: () {},
              color: AppColors.textPrimary,
            ),
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              'N',
              style: GoogleFonts.inter(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            const Icon(Icons.search_rounded,
                color: AppColors.textHint, size: 20),
            const SizedBox(width: 8),
            Text(
              'Tìm dự án, nhà đầu tư...',
              style: GoogleFonts.inter(
                  fontSize: 14, color: AppColors.textHint),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;

  const _SectionHeader({required this.title, this.actionLabel});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const Spacer(),
        if (actionLabel != null)
          TextButton(
            onPressed: () {},
            style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 0)),
            child: Text(
              actionLabel!,
              style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary),
            ),
          ),
      ],
    );
  }
}

class _FeaturedBanner extends StatefulWidget {
  @override
  State<_FeaturedBanner> createState() => _FeaturedBannerState();
}

class _FeaturedBannerState extends State<_FeaturedBanner> {
  int _current = 0;

  final _banners = [
    (
      gradient: const LinearGradient(
        colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
      ),
      label: 'STARTUP WEEKEND',
      title: 'Tham gia\nStartup Weekend 2024',
      sub: '15-17 tháng 11 tại FPT Hà Nội',
      icon: Icons.event_rounded,
    ),
    (
      gradient: const LinearGradient(
        colors: [Color(0xFF059669), Color(0xFF10B981)],
      ),
      label: 'MENTORSHIP',
      title: 'Kết nối với\nMentor 1:1',
      sub: 'Đăng ký nhận tư vấn miễn phí',
      icon: Icons.handshake_outlined,
    ),
    (
      gradient: const LinearGradient(
        colors: [Color(0xFFD97706), Color(0xFFF59E0B)],
      ),
      label: 'PITCHING',
      title: 'Pitch Day\nMùa Xuân 2024',
      sub: 'Cơ hội gặp nhà đầu tư tiềm năng',
      icon: Icons.mic_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 160,
          child: PageView.builder(
            onPageChanged: (i) => setState(() => _current = i),
            itemCount: _banners.length,
            itemBuilder: (_, i) {
              final b = _banners[i];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  gradient: b.gradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              b.label,
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            b.title,
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            b.sub,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(b.icon,
                        color: Colors.white.withOpacity(0.3), size: 64),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _banners.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _current ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == _current
                    ? AppColors.primary
                    : AppColors.border,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  static const _categories = [
    (icon: Icons.computer_rounded, label: 'Công nghệ', color: Color(0xFFEEF2FF)),
    (icon: Icons.storefront_rounded, label: 'Thương mại', color: Color(0xFFFEF3C7)),
    (icon: Icons.health_and_safety_rounded, label: 'Y tế', color: Color(0xFFF0FDF4)),
    (icon: Icons.school_rounded, label: 'Giáo dục', color: Color(0xFFFDF4FF)),
    (icon: Icons.eco_rounded, label: 'Nông nghiệp', color: Color(0xFFF0FDF4)),
    (icon: Icons.more_horiz_rounded, label: 'Khác', color: Color(0xFFF9FAFB)),
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.1,
      children: _categories.map((c) => _CategoryItem(cat: c)).toList(),
    );
  }
}

class _CategoryItem extends StatelessWidget {
  final ({IconData icon, String label, Color color}) cat;

  const _CategoryItem({required this.cat});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        decoration: BoxDecoration(
          color: cat.color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(cat.icon, size: 28, color: AppColors.textPrimary),
            const SizedBox(height: 6),
            Text(
              cat.label,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final int index;

  const _ProjectCard({required this.index});

  static const _projects = [
    (name: 'EduPath', stage: 'Seed', cat: 'Giáo dục', likes: 142, raised: '200tr'),
    (name: 'FarmTech', stage: 'Pre-seed', cat: 'Nông nghiệp', likes: 89, raised: '80tr'),
    (name: 'MedAssist AI', stage: 'Series A', cat: 'Y tế', likes: 214, raised: '2 tỷ'),
    (name: 'GreenBox', stage: 'Pre-seed', cat: 'Môi trường', likes: 67, raised: '50tr'),
    (name: 'LegalAI', stage: 'Seed', cat: 'Pháp lý', likes: 103, raised: '500tr'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = _projects[index % _projects.length];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: AppColors.gradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                p.name[0],
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      p.name,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StageChip(stage: p.stage),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  p.cat,
                  style: GoogleFonts.inter(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.favorite_outline_rounded,
                        size: 14, color: AppColors.textHint),
                    const SizedBox(width: 4),
                    Text('${p.likes}',
                        style: GoogleFonts.inter(
                            fontSize: 12, color: AppColors.textHint)),
                    const SizedBox(width: 16),
                    Icon(Icons.bar_chart_rounded,
                        size: 14, color: AppColors.textHint),
                    const SizedBox(width: 4),
                    Text('Đã gọi: ${p.raised}',
                        style: GoogleFonts.inter(
                            fontSize: 12, color: AppColors.textHint)),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.textHint, size: 20),
        ],
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  final String stage;

  const _StageChip({required this.stage});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        stage,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
