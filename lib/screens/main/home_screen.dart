import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Color constants ──────────────────────────────────────────────────────────

const _pillGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFDEC3EC), Color(0xFFCAE7FC)],
);

const _storyRingGradient = SweepGradient(
  startAngle: 0,
  endAngle: 6.28,
  colors: [
    Color(0xFFDEC3EC),
    Color(0xFF9EAEF8),
    Color(0xFFCAE7FC),
    Color(0xFFDBFCFB),
    Color(0xFFDEC3EC),
  ],
  stops: [0.0, 0.25, 0.5, 0.75, 1.0],
);

// ─── Home Screen ─────────────────────────────────────────────────────────────

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _HomeAppBar(),
          _SliverStoriesRow(),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _PostCard(index: i),
                ),
                childCount: 6,
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 110)),
        ],
      ),
    );
  }
}

// ─── App Bar ──────────────────────────────────────────────────────────────────

class _HomeAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      elevation: 0,
      scrolledUnderElevation: 2,
      floating: true,
      snap: true,
      toolbarHeight: 64,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            // Menu button
            _MenuButton(),
            // Logo
            const Spacer(),
            Text(
              'Snaf',
              style: GoogleFonts.balooBhai2(
                fontSize: 32,
                fontWeight: FontWeight.w400,
                color: Colors.black,
                height: 1,
                letterSpacing: -0.5,
              ),
            ),
            const Spacer(),
            // Right: fire + points
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _GradientPill(
                  width: 38,
                  height: 34,
                  child: Icon(
                    Icons.local_fire_department_rounded,
                    size: 20,
                    color: Colors.deepOrange.shade500,
                  ),
                ),
                const SizedBox(width: 6),
                _GradientPill(
                  width: 92,
                  height: 34,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        size: 15,
                        color: Color(0xFF7B5EA7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '0 point',
                        style: GoogleFonts.balooBhai2(
                          fontSize: 12,
                          color: Colors.black87,
                          height: 1,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => HapticFeedback.lightImpact(),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFF0EAF8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFCBB0E8).withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Icon(Icons.menu_rounded, size: 20, color: Color(0xFF5C3E7E)),
      ),
    );
  }
}

class _GradientPill extends StatelessWidget {
  final double width;
  final double height;
  final Widget child;

  const _GradientPill({
    required this.width,
    required this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        gradient: _pillGradient,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9EAEF8).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

// ─── Stories Row ─────────────────────────────────────────────────────────────

class _SliverStoriesRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        height: 88,
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Color(0x18000000),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          itemCount: 9,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (_, i) => i == 0 ? const _AddStory() : _StoryAvatar(index: i),
        ),
      ),
    );
  }
}

class _AddStory extends StatelessWidget {
  const _AddStory();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => HapticFeedback.lightImpact(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _pillGradient,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9EAEF8).withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.person_rounded,
                  size: 28,
                  color: Color(0xFF7B5EA7),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF7B5EA7),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x30000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add, size: 14, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const _storyBgColors = [
  Color(0xFFEDD3E9),
  Color(0xFFD3DCF5),
  Color(0xFFD3EEF5),
  Color(0xFFEED3D3),
  Color(0xFFD3F5EE),
  Color(0xFFF5EED3),
  Color(0xFFE5D3F5),
  Color(0xFFD3F5D5),
];

class _StoryAvatar extends StatelessWidget {
  final int index;

  const _StoryAvatar({required this.index});

  @override
  Widget build(BuildContext context) {
    final bg = _storyBgColors[(index - 1) % _storyBgColors.length];

    return GestureDetector(
      onTap: () => HapticFeedback.lightImpact(),
      child: Container(
        width: 64,
        height: 64,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: _storyRingGradient,
        ),
        child: Center(
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bg,
            ),
            child: const Icon(Icons.person_rounded, size: 24, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

// ─── Post Card ────────────────────────────────────────────────────────────────

final _postGradients = <Gradient>[
  const RadialGradient(
    center: Alignment(0, -0.45),
    radius: 1.25,
    colors: [
      Color(0xFFE1B4E7),
      Color(0xFF9EAEF8),
      Color(0xFFBDD5FC),
      Color(0xFFDBFCFB),
    ],
    stops: [0.0, 0.22, 0.61, 1.0],
  ),
  const RadialGradient(
    center: Alignment(0, -0.4),
    radius: 1.15,
    colors: [
      Color(0xFFBDC8FF),
      Color(0xFFE4E3F6),
      Color(0xFFEDCAF1),
      Color(0xFFE7DAF4),
      Color(0xFFDBFCFB),
    ],
    stops: [0.18, 0.40, 0.53, 0.65, 1.0],
  ),
  const SweepGradient(
    startAngle: 1.57,
    endAngle: 7.85,
    colors: [
      Color(0xFF9EAEF8),
      Color(0xFFBDD6FB),
      Color(0xFFE1B4E7),
      Color(0xFFDBFCFB),
      Color(0xFFBDD5FC),
      Color(0xFF9EAEF8),
    ],
    stops: [0.0, 0.31, 0.75, 0.93, 0.96, 1.0],
  ),
  const SweepGradient(
    startAngle: 1.57,
    endAngle: 7.85,
    colors: [
      Color(0xFFDBFCFB),
      Color(0xFFE1B4E7),
      Color(0xFFDEDCF2),
      Color(0xFF9EAEF8),
      Color(0xFFBCD5FC),
      Color(0xFFDBFCFB),
    ],
    stops: [0.0, 0.13, 0.31, 0.55, 0.71, 0.87],
  ),
];

const _imageBgGradients = [
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8D5F5), Color(0xFFBFC8F8)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD5E5F8), Color(0xFFBFE5E8)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFDEF0D8), Color(0xFFD5EEF5)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF8E8D5), Color(0xFFF5D5E8)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8F5D5), Color(0xFFD5F5EE)],
  ),
  LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF5D5EE), Color(0xFFD5D5F8)],
  ),
];

const _foodIcons = [
  Icons.ramen_dining_rounded,
  Icons.lunch_dining_rounded,
  Icons.rice_bowl_rounded,
  Icons.set_meal_rounded,
  Icons.breakfast_dining_rounded,
  Icons.local_pizza_rounded,
];

const _captions = [
  'Mỗi ngày một bước nhỏ, kiên trì sẽ tạo nên kết quả lớn.',
  'Bữa trưa lành mạnh cho ngày năng động!',
  'Healthy eating starts with a healthy choice.',
  'Món ăn yêu thích hôm nay thật tuyệt vời!',
  'Clean eating, happy living 🌿',
  'Dinh dưỡng cân bằng, cơ thể khoẻ mạnh.',
];

const _hashtags = [
  '#Lunch #Healthy',
  '#Dinner #CleanEat',
  '#Breakfast #Fit',
  '#Salad #FoodLover',
  '#Smoothie #Detox',
  '#Protein #Energy',
];

const _likes = [142, 89, 214, 67, 103, 57];
const _comments = [23, 11, 45, 8, 17, 6];

class _PostCard extends StatefulWidget {
  final int index;

  const _PostCard({required this.index});

  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard>
    with SingleTickerProviderStateMixin {
  bool _liked = false;
  late final AnimationController _heartCtrl;
  late final Animation<double> _heartScale;

  @override
  void initState() {
    super.initState();
    _heartCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _heartScale = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _heartCtrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _heartCtrl.dispose();
    super.dispose();
  }

  void _toggleLike() {
    HapticFeedback.lightImpact();
    setState(() => _liked = !_liked);
    _heartCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.index;
    final gradient = _postGradients[i % _postGradients.length];
    final imgGradient = _imageBgGradients[i % _imageBgGradients.length];
    final caption = _captions[i % _captions.length];
    final hashtag = _hashtags[i % _hashtags.length];
    final baseLikes = _likes[i % _likes.length];
    final baseComments = _comments[i % _comments.length];
    final foodIcon = _foodIcons[i % _foodIcons.length];
    final isFirst = i == 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: gradient,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9EAEF8).withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── User header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _pillGradient,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF9EAEF8).withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 20,
                    color: Color(0xFF7B5EA7),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'User',
                        style: GoogleFonts.baloo2(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        isFirst ? '08:30  •  17/06/2026' : '08:30  •  xx/xx/xxxx',
                        style: GoogleFonts.baloo2(
                          fontSize: 10,
                          color: Colors.black54,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => HapticFeedback.lightImpact(),
                  child: const Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: Colors.black45,
                  ),
                ),
              ],
            ),
          ),

          // ── Food image + nutrition overlay
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Placeholder image
                    Container(
                      decoration: BoxDecoration(gradient: imgGradient),
                      child: Icon(
                        foodIcon,
                        size: 72,
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                    // Bottom fade
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.12),
                            ],
                            stops: const [0.5, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Nutrition overlay — bottom-right
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: _NutritionOverlay(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Caption
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$caption\n',
                    style: GoogleFonts.baloo2(
                      fontSize: 11,
                      color: Colors.black87,
                      height: 1.45,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  TextSpan(
                    text: hashtag,
                    style: GoogleFonts.baloo2(
                      fontSize: 11,
                      color: const Color(0xFF626FFA),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Action bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                // Like
                ScaleTransition(
                  scale: _heartScale,
                  child: GestureDetector(
                    onTap: _toggleLike,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            _liked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            key: ValueKey(_liked),
                            size: 22,
                            color: _liked
                                ? const Color(0xFFE84393)
                                : Colors.black54,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${baseLikes + (_liked ? 1 : 0)}',
                          style: GoogleFonts.baloo2(
                            fontSize: 12,
                            color: Colors.black54,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                // Comment
                GestureDetector(
                  onTap: () => HapticFeedback.lightImpact(),
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 20,
                        color: Colors.black54,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$baseComments',
                        style: GoogleFonts.baloo2(
                          fontSize: 12,
                          color: Colors.black54,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                // Share
                GestureDetector(
                  onTap: () => HapticFeedback.lightImpact(),
                  child: const Icon(
                    Icons.share_outlined,
                    size: 20,
                    color: Colors.black54,
                  ),
                ),
                const Spacer(),
                // How to cook pill
                _HowToCookPill(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Nutrition Overlay ────────────────────────────────────────────────────────

class _NutritionOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(10),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          width: 140,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          color: Colors.white.withValues(alpha: 0.22),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NutrientLine(label: 'Fat', value: '0%', isHeader: false),
              SizedBox(height: 4),
              _NutrientLine(label: 'Protein', value: '0%', isHeader: false),
              SizedBox(height: 4),
              _NutrientLine(label: 'Carbs', value: '0%', isHeader: false),
              Padding(
                padding: EdgeInsets.symmetric(vertical: 5),
                child: Divider(
                  color: Colors.white54,
                  height: 1,
                  thickness: 0.5,
                ),
              ),
              _NutrientLine(label: 'Calo', value: '0%', isHeader: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutrientLine extends StatelessWidget {
  final String label;
  final String value;
  final bool isHeader;

  const _NutrientLine({
    required this.label,
    required this.value,
    required this.isHeader,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isHeader ? Colors.black87 : Colors.white;
    final fontSize = isHeader ? 11.0 : 9.5;
    final fontWeight = isHeader ? FontWeight.w600 : FontWeight.w500;

    return Row(
      children: [
        Container(
          width: isHeader ? 8 : 6,
          height: isHeader ? 8 : 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isHeader
                ? const Color(0xFF9EAEF8)
                : Colors.white.withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.baloo2(
              fontSize: fontSize,
              color: textColor,
              fontWeight: fontWeight,
              height: 1,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.baloo2(
            fontSize: fontSize,
            color: textColor,
            fontWeight: fontWeight,
            height: 1,
          ),
        ),
      ],
    );
  }
}

// ─── How To Cook Pill ─────────────────────────────────────────────────────────

class _HowToCookPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => HapticFeedback.lightImpact(),
      child: Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: _pillGradient,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF9EAEF8).withValues(alpha: 0.3),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              size: 11,
              color: Color(0xFF7B5EA7),
            ),
            const SizedBox(width: 4),
            Text(
              'How to cook?',
              style: GoogleFonts.baloo2(
                fontSize: 10,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
