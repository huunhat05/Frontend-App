import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/post.dart';
import '../../utils/responsive.dart';
import '../../widgets/neu/neu.dart';

// ─── Cached text styles ───────────────────────────────────────────────────────
// Hoisted to static fields so GoogleFonts is resolved once per process, not
// on every rebuild.  The _PostCard is a StatefulWidget that calls setState
// on like-tap; without hoisting, every like toggle triggers a GoogleFonts
// lookup for every Text widget in the card.

class _HS {
  // App bar / logo
  static final appBarTitle = GoogleFonts.balooBhai2(
    fontSize: 32,
    fontWeight: FontWeight.w400,
    color: Colors.black,
    height: 1,
    letterSpacing: -0.5,
  );
  static final pillPoints = GoogleFonts.balooBhai2(
    fontSize: 12,
    color: Colors.black87,
    height: 1,
    fontWeight: FontWeight.w500,
  );
  // Post card — rebuilt on each like toggle
  static final postUser = GoogleFonts.baloo2(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.black,
    height: 1.1,
  );
  static final postDate = GoogleFonts.baloo2(
    fontSize: 10,
    color: Colors.black54,
    height: 1.2,
  );
  static final postCaptionBody = GoogleFonts.baloo2(
    fontSize: 11,
    color: Colors.black87,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );
  static final postCaptionHash = GoogleFonts.baloo2(
    fontSize: 11,
    color: const Color(0xFF626FFA),
    fontWeight: FontWeight.w500,
  );
  static final postActionCount = GoogleFonts.baloo2(
    fontSize: 12,
    color: Colors.black54,
    height: 1,
  );
  static final howToCook = GoogleFonts.baloo2(
    fontSize: 10,
    color: Colors.black87,
    fontWeight: FontWeight.w500,
    height: 1,
  );
  // Nutrition overlay — const widget, but styles used in build
  static final nutrientNormal = GoogleFonts.baloo2(
    fontSize: 9.5,
    color: Colors.white,
    fontWeight: FontWeight.w500,
    height: 1,
  );
  static final nutrientHeader = GoogleFonts.baloo2(
    fontSize: 11,
    color: Colors.black87,
    fontWeight: FontWeight.w600,
    height: 1,
  );
}

// ─── Color constants ──────────────────────────────────────────────────────────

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
    // LayoutBuilder (box) thay cho SliverLayoutBuilder: SliverConstraints đổi
    // theo vị trí cuộn → SliverLayoutBuilder dựng lại cả list MỖI frame khi
    // cuộn (build + layout lại mọi card) → giật. Box constraints thì không.
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
          builder: (context, box) => CustomScrollView(
                physics: const BouncingScrollPhysics(),
                // Pre-build cards up to 900 logical pixels beyond the visible edge.
                // Each PostCard has a SweepGradient/RadialGradient + BoxShadow that
                // triggers a heavy rasterization pass the frame the card enters the
                // viewport. A larger cacheExtent moves that work to frames where the
                // card is still off-screen, eliminating the "scroll-in spike" that
                // makes up/down panning feel janky.
                // 900 lp ≈ ~2 cards on most phones (each card ≈ ~380 lp tall).
                cacheExtent: 900,
                slivers: [
                  const _HomeAppBar(),
                  const _SliverStoriesRow(),
                  // Nội dung rộng (web/desktop): feed 2 cột; còn lại giữ list 1 cột.
                  if (box.maxWidth >= kWideContentWidth)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      sliver: SliverToBoxAdapter(child: _TwoColumnFeed()),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          // NeuCard tự chừa 6px lớp đáy → 10 + 6 ≈ gap cũ.
                          // RepaintBoundary: cô lập raster từng card (gradient + bóng).
                          (_, i) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: RepaintBoundary(
                              child: _PostCard(post: _mockPosts[i]),
                            ),
                          ),
                          childCount: _mockPosts.length,
                        ),
                      ),
                    ),
                  // +6 cho độ dày neu của thanh nav.
                  const SliverPadding(padding: EdgeInsets.only(bottom: 116)),
                ],
              )),
    );
  }
}

// ─── Feed 2 cột (màn rộng) ───────────────────────────────────────────────────
//
// Card có chiều cao tuỳ caption → chia post xen kẽ vào 2 cột (kiểu masonry)
// thay vì SliverGrid với mainAxisExtent cố định để tránh overflow.

class _TwoColumnFeed extends StatelessWidget {
  Widget _column(Iterable<Post> posts) => Column(
        children: [
          for (final post in posts)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: RepaintBoundary(child: _PostCard(post: post)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final left = <Post>[];
    final right = <Post>[];
    for (var i = 0; i < _mockPosts.length; i++) {
      (i.isEven ? left : right).add(_mockPosts[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _column(left)),
        const SizedBox(width: 20),
        Expanded(child: _column(right)),
      ],
    );
  }
}

// ─── App Bar ──────────────────────────────────────────────────────────────────

class _HomeAppBar extends StatelessWidget {
  const _HomeAppBar();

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
            const _MenuButton(),
            // Logo
            const Spacer(),
            Text('Snaf', style: _HS.appBarTitle),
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
                      Text('0 point', style: _HS.pillPoints),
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
  const _MenuButton();

  @override
  Widget build(BuildContext context) {
    // Neu icon button pastel.
    return NeuIconButton(
      icon: Icons.menu_rounded,
      size: 42,
      iconSize: 20,
      iconColor: const Color(0xFF5C3E7E),
      tone: NeuTones.pastelPill,
      onPressed: () => HapticFeedback.lightImpact(),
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
    // Neu chip pastel (không bấm được — giữ như bản gốc).
    return NeuChip(
      tone: NeuTones.pastelPill,
      width: width,
      height: height,
      radius: height / 2,
      padding: EdgeInsets.zero,
      child: child,
    );
  }
}

// ─── Stories Row ─────────────────────────────────────────────────────────────

class _SliverStoriesRow extends StatelessWidget {
  const _SliverStoriesRow();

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
          itemBuilder: (_, i) =>
              i == 0 ? const _AddStory() : _StoryAvatar(index: i),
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
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Nút tạo story — neu icon button 60 pastel.
            NeuIconButton(
              icon: Icons.person_rounded,
              size: 60,
              iconSize: 28,
              iconColor: const Color(0xFF7B5EA7),
              tone: NeuTones.pastelPill,
              onPressed: () => HapticFeedback.lightImpact(),
            ),
            // Badge "+" — khối neu mauve, lớp đáy S.
            Positioned(
              right: -2,
              bottom: 2,
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: NeuDepth.s),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: neuDeco(
                      NeuTones.mauve,
                      r: 11,
                      d: NeuDepth.s,
                      glow: false,
                    ),
                    child: const Icon(Icons.add, size: 14, color: Colors.white),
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
            child:
                const Icon(Icons.person_rounded, size: 24, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

// ─── Post Card ────────────────────────────────────────────────────────────────
//
// Mock feed data — replaces the old parallel arrays.
// Note: the original code had 4 card gradients and 6 image gradients, so
// cardGradient wrapped with modulo 4 (posts 4 & 5 reuse grads 0 & 1).
// Those values are baked in explicitly below to preserve identical rendering.

final _mockPosts = <Post>[
  const Post(
    caption: 'Mỗi ngày một bước nhỏ, kiên trì sẽ tạo nên kết quả lớn.',
    hashtag: '#Lunch #Healthy',
    likes: 142,
    comments: 23,
    foodIcon: Icons.ramen_dining_rounded,
    cardGradient: RadialGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFE8D5F5), Color(0xFFBFC8F8)],
    ),
    date: '08:30  •  17/06/2026',
  ),
  const Post(
    caption: 'Bữa trưa lành mạnh cho ngày năng động!',
    hashtag: '#Dinner #CleanEat',
    likes: 89,
    comments: 11,
    foodIcon: Icons.lunch_dining_rounded,
    cardGradient: RadialGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFD5E5F8), Color(0xFFBFE5E8)],
    ),
    date: '08:30  •  xx/xx/xxxx',
  ),
  const Post(
    caption: 'Healthy eating starts with a healthy choice.',
    hashtag: '#Breakfast #Fit',
    likes: 214,
    comments: 45,
    foodIcon: Icons.rice_bowl_rounded,
    cardGradient: SweepGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFDEF0D8), Color(0xFFD5EEF5)],
    ),
    date: '08:30  •  xx/xx/xxxx',
  ),
  const Post(
    caption: 'Món ăn yêu thích hôm nay thật tuyệt vời!',
    hashtag: '#Salad #FoodLover',
    likes: 67,
    comments: 8,
    foodIcon: Icons.set_meal_rounded,
    cardGradient: SweepGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF8E8D5), Color(0xFFF5D5E8)],
    ),
    date: '08:30  •  xx/xx/xxxx',
  ),
  const Post(
    caption: 'Clean eating, happy living 🌿',
    hashtag: '#Smoothie #Detox',
    likes: 103,
    comments: 17,
    foodIcon: Icons.breakfast_dining_rounded,
    // cardGradient wraps: post[4] reuses _postGradients[0]
    cardGradient: RadialGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFE8F5D5), Color(0xFFD5F5EE)],
    ),
    date: '08:30  •  xx/xx/xxxx',
  ),
  const Post(
    caption: 'Dinh dưỡng cân bằng, cơ thể khoẻ mạnh.',
    hashtag: '#Protein #Energy',
    likes: 57,
    comments: 6,
    foodIcon: Icons.local_pizza_rounded,
    // cardGradient wraps: post[5] reuses _postGradients[1]
    cardGradient: RadialGradient(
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
    imageGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF5D5EE), Color(0xFFD5D5F8)],
    ),
    date: '08:30  •  xx/xx/xxxx',
  ),
];

class _PostCard extends StatefulWidget {
  final Post post;

  const _PostCard({required this.post});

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
    final post = widget.post;

    // Neu card r28: giữ gradient gốc của post; lớp đáy/glow tone pastel
    // (lệch spec mainWhite → pastelPill: lớp đáy trắng quá nhạt dưới card
    // nhiều màu). Không clip — nội dung đã có padding trong, không chạm mép.
    return NeuCard(
      tone: NeuTones.pastelPill,
      padding: EdgeInsets.zero,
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
                      Text('User', style: _HS.postUser),
                      Text(post.date, style: _HS.postDate),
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
                      decoration: BoxDecoration(gradient: post.imageGradient),
                      child: Icon(
                        post.foodIcon,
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
                    const Positioned(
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
                      text: '${post.caption}\n', style: _HS.postCaptionBody),
                  TextSpan(text: post.hashtag, style: _HS.postCaptionHash),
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
                          '${post.likes + (_liked ? 1 : 0)}',
                          style: _HS.postActionCount,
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
                      Text('${post.comments}', style: _HS.postActionCount),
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
                const _HowToCookPill(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Nutrition Overlay ────────────────────────────────────────────────────────

// BackdropFilter (ImageFilter.blur) was removed here — it forced a GPU
// compositing layer per post card in the scrolling list, which caused
// consistent frame drops on low-end devices (realme RMX3630 class GPU).
// The frosted look is approximated with a semi-transparent white fill
// (visually indistinguishable at this overlay size and opacity level).
class _NutritionOverlay extends StatelessWidget {
  const _NutritionOverlay();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(10),
      ),
      child: Container(
        width: 140,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        // Dark translucent scrim replaces the BackdropFilter GPU blur pass.
        // Keeps white body text readable (same appearance as the original
        // frosted-glass effect — blurred backdrops darken perceived lightness).
        color: Colors.black.withValues(alpha: 0.30),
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
    final style = isHeader ? _HS.nutrientHeader : _HS.nutrientNormal;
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
        Expanded(child: Text(label, style: style)),
        Text(value, style: style),
      ],
    );
  }
}

// ─── How To Cook Pill ─────────────────────────────────────────────────────────

class _HowToCookPill extends StatelessWidget {
  const _HowToCookPill();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => HapticFeedback.lightImpact(),
      child: Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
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
            Text('How to cook?', style: _HS.howToCook),
          ],
        ),
      ),
    );
  }
}
