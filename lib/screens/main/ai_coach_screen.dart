import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/coach_message.dart';
import '../../providers/home_provider.dart';
import '../../providers/coach_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../theme/app_colors.dart';
import '../../utils/responsive.dart';
import '../../widgets/layout/desktop_frame.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/app_toast.dart';

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

/// Nền vùng chat — tím rất nhạt để thẻ trả lời trắng của AI nổi lên.
const _kBg = Color(0xFFF7F5FB);
const _kLine = Color(0xFFE6E0F0);
const _kViolet = Color(0xFF6233C4);
const _kVioletInk = Color(0xFF5826A8);
const _kError = Color(0xFFB91C1C);

/// Cùng gradient với nút clay tím ([ClayPalette.violet]) — bong bóng người
/// dùng và avatar AI cùng một màu thương hiệu.
const _kVioletGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF8257E0), Color(0xFF6233C4)],
);

const _kStarterPrompts = [
  'Hôm nay tôi ăn ổn không?',
  'Tối nay nên ăn gì?',
  'Tuần này tôi ăn uống thế nào?',
  'Làm sao để ăn đủ protein?',
];

const _kPromptIcons = [
  Icons.fact_check_outlined,
  Icons.dinner_dining_outlined,
  Icons.insights_rounded,
  Icons.egg_alt_outlined,
];

/// Màn AI Coach — trò chuyện dinh dưỡng với AI (thay cho tab "Tin nhắn" mock
/// trước đây). Cùng slot tab/route với `MessagesScreen` cũ.
class AiCoachScreen extends ConsumerStatefulWidget {
  const AiCoachScreen({super.key});

  @override
  ConsumerState<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends ConsumerState<AiCoachScreen> {
  final _scrollCtrl = ScrollController();
  final _inputCtrl = TextEditingController();
  final _inputFocus = FocusNode();
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _inputCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    // ListView reverse:true — cuối danh sách (offset lớn) = tin nhắn CŨ nhất.
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 80) {
      _maybeLoadMore();
    }
  }

  Future<void> _maybeLoadMore() async {
    if (_loadingMore) return;
    final state = ref.read(coachChatNotifierProvider).valueOrNull;
    if (state == null || !state.hasMore || state.loadingMore) return;
    _loadingMore = true;
    await ref.read(coachChatNotifierProvider.notifier).loadMore();
    _loadingMore = false;
  }

  Future<void> _send([String? text]) async {
    final content = (text ?? _inputCtrl.text).trim();
    if (content.isEmpty) return;
    _inputCtrl.clear();
    FocusScope.of(context).unfocus();
    // reverse:true list → 0.0 luôn là tin nhắn mới nhất, không cần animate.
    _afterSend(await ref.read(coachChatNotifierProvider.notifier).send(content));
  }

  Future<void> _retry(CoachMessage msg) async {
    _afterSend(await ref.read(coachChatNotifierProvider.notifier).retry(msg));
  }

  void _afterSend(bool limitExceeded) {
    if (!mounted) return;
    if (limitExceeded) {
      ref.read(entitlementsProvider.notifier).markExhausted(AiFeature.coach);
      showPaywall(context, PaywallReason.coachLimit);
    } else {
      ref.read(entitlementsProvider.notifier).refresh();
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppToast.success(context, 'Đã sao chép câu trả lời');
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => NeuDialogShell(
        icon: Icons.delete_outline_rounded,
        iconTone: NeuTones.errorSoft,
        iconColor: AppColors.error,
        title: 'Xoá lịch sử trò chuyện?',
        message: 'Toàn bộ tin nhắn với AI Coach sẽ bị xoá vĩnh viễn.',
        actions: [
          NeuButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            tone: NeuTones.error,
            height: 48,
            child: Text('Xoá', style: NeuText.button16Ink),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(double.infinity, 44),
            ),
            child: Text('Huỷ',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(coachChatNotifierProvider.notifier).clearHistory();
    } on ApiException catch (e) {
      _showSnack(e.friendlyMessage);
    } catch (_) {
      _showSnack('Có lỗi xảy ra, vui lòng thử lại.');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.error(context, message);
  }

  /// Điền sẵn câu hỏi do thẻ nhận xét ở Home gửi sang (không tự gửi — để
  /// người dùng xem/sửa rồi bấm gửi, vì mỗi tin nhắn tốn 1 lượt Coach).
  void _applyDraft(String? draft) {
    if (draft == null || draft.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _inputCtrl.text = draft;
      _inputCtrl.selection = TextSelection.collapsed(offset: draft.length);
      ref.read(coachDraftProvider.notifier).state = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(coachChatNotifierProvider);
    _applyDraft(ref.watch(coachDraftProvider));
    final state = asyncState.valueOrNull;
    final isPro = ref.watch(entitlementsProvider).valueOrNull?.isPro ?? false;

    final menu = PopupMenuButton<String>(
      tooltip: 'Tuỳ chọn',
      icon: const Icon(Icons.more_vert_rounded, color: _kInk),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (v) {
        if (v == 'clear') _confirmClear();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'clear',
          child: Row(
            children: [
              const Icon(Icons.delete_outline_rounded, size: 20, color: _kError),
              const SizedBox(width: 10),
              Text('Xoá lịch sử trò chuyện',
                  style: GoogleFonts.inter(fontSize: 14, color: _kInk)),
            ],
          ),
        ),
      ],
    );

    final quota = state == null
        ? null
        : _QuotaPill(
            remaining: state.remainingToday,
            limit: state.dailyLimit,
            onTap: isPro ? null : () => showPaywall(context, PaywallReason.coachLimit),
          );

    return LayoutBuilder(
      builder: (context, box) {
        // PC: bỏ app bar kiểu điện thoại, dùng tiêu đề trang + khung chat giữa.
        final wide = box.maxWidth >= kWideContentWidth;
        final chat = MaxWidthBox(
          maxWidth: 820,
          child: asyncState.when(
            loading: () => const Center(child: CircularProgressIndicator(color: _kViolet)),
            error: (e, _) => _ErrorBody(
              message: e is ApiException ? e.friendlyMessage : 'Không tải được lịch sử trò chuyện.',
              onRetry: () => ref.invalidate(coachChatNotifierProvider),
            ),
            data: (state) => _buildChat(state, isPro: isPro, wide: wide),
          ),
        );
        return Scaffold(
          backgroundColor: _kBg,
          appBar: wide
              ? null
              : AppBar(
                  backgroundColor: Colors.white,
                  toolbarHeight: 64,
                  titleSpacing: 16,
                  shape: const Border(bottom: BorderSide(color: _kLine)),
                  title: const _CoachTitle(),
                  actions: [
                    if (quota != null) quota,
                    menu,
                    const SizedBox(width: 4),
                  ],
                ),
          body: SafeArea(
            child: wide
                ? Column(
                    children: [
                      PageHeader(
                        title: 'AI Coach',
                        subtitle: 'Hỏi về bữa ăn, mục tiêu và thói quen dinh dưỡng của bạn.',
                        actions: [if (quota != null) quota, menu],
                        padding: const EdgeInsets.fromLTRB(32, 28, 24, 8),
                      ),
                      Expanded(child: chat),
                    ],
                  )
                : chat,
          ),
        );
      },
    );
  }

  Widget _buildChat(CoachChatState state, {required bool isPro, bool wide = false}) {
    final bottom = state.limitReached
        ? _LimitCard(
            isPro: isPro,
            onUpgrade: () => showPaywall(context, PaywallReason.coachLimit),
          )
        : _buildInputBar(state);

    if (state.messages.isEmpty) {
      return Column(
        children: [
          Expanded(child: _EmptyState(onPickPrompt: _send, wide: wide)),
          bottom,
        ],
      );
    }

    // reverse:true → index 0 hiển thị ở đáy (mới nhất). Đảo danh sách
    // cũ→mới thành mới→cũ để khớp.
    final reversedMessages = state.messages.reversed.toList();

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            reverse: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            itemCount: reversedMessages.length +
                (state.sending ? 1 : 0) +
                (state.loadingMore || state.historyLocked ? 1 : 0),
            itemBuilder: (context, i) {
              if (state.sending && i == 0) {
                return const _TypingIndicator();
              }
              final offset = state.sending ? 1 : 0;
              final idx = i - offset;
              if (idx < reversedMessages.length) {
                final msg = reversedMessages[idx];
                // Mốc ngày phía trên tin đầu tiên của mỗi ngày (tin kế tiếp
                // trong danh sách đảo là tin CŨ hơn).
                final older = idx + 1 < reversedMessages.length
                    ? reversedMessages[idx + 1]
                    : null;
                final showDate = older == null ||
                    !DateUtils.isSameDay(older.createdAt, msg.createdAt);
                // stretch: Column mặc định căn giữa → bong bóng người dùng
                // (tự co theo nội dung) bị kéo vào giữa thay vì sát phải.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showDate) _DateSeparator(date: msg.createdAt),
                    _MessageBubble(
                      message: msg,
                      onRetry: msg.failed ? () => _retry(msg) : null,
                      onCopy: () => _copy(msg.content),
                    ),
                  ],
                );
              }
              // Gói Free: tin cũ hơn N ngày bị ẩn → dòng mời nâng cấp ở đầu lịch sử.
              if (state.historyLocked) {
                return _HistoryLockedBanner(
                  onUpgrade: () => showPaywall(context, PaywallReason.coachHistory),
                );
              }
              // Cuối danh sách (tin nhắn cũ nhất) — chỉ báo đang tải thêm.
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _kViolet),
                  ),
                ),
              );
            },
          ),
        ),
        bottom,
      ],
    );
  }

  Widget _buildInputBar(CoachChatState state) {
    final enabled = !state.sending;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: ListenableBuilder(
        listenable: Listenable.merge([_inputCtrl, _inputFocus]),
        builder: (context, _) {
          final focused = _inputFocus.hasFocus;
          final canSend = enabled && _inputCtrl.text.trim().isNotEmpty;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(18, 4, 5, 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: focused ? const Color(0xFFA78BFA) : _kLine,
                width: focused ? 1.6 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6233C4).withValues(alpha: focused ? .14 : .08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: TextField(
                      controller: _inputCtrl,
                      focusNode: _inputFocus,
                      enabled: enabled,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                      keyboardType: TextInputType.multiline,
                      cursorColor: _kViolet,
                      style: GoogleFonts.inter(fontSize: 15, height: 1.45, color: _kInk),
                      decoration: neuBareInputDecoration(
                        hintText: state.sending ? 'AI Coach đang trả lời...' : 'Hỏi AI Coach về bữa ăn...',
                        hintStyle: GoogleFonts.inter(fontSize: 15, height: 1.45, color: const Color(0xFF9CA3AF)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                NeuIconButton(
                  icon: Icons.arrow_upward_rounded,
                  size: 44,
                  depth: NeuDepth.s,
                  tone: NeuTones.violet,
                  iconSize: 22,
                  tooltip: 'Gửi',
                  onPressed: canSend ? () => _send() : null,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Header ──────────────────────────────────────────────────────────────────

class _CoachAvatar extends StatelessWidget {
  final double size;
  const _CoachAvatar({this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: _kVioletGradient,
        border: Border.all(color: Colors.white, width: size >= 64 ? 4 : 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6233C4).withValues(alpha: .28),
            blurRadius: size * .4,
            offset: Offset(0, size * .12),
          ),
        ],
      ),
      child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: size * .48),
    );
  }
}

class _CoachTitle extends StatelessWidget {
  const _CoachTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _CoachAvatar(size: 40),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AI Coach', style: NeuText.heading18.copyWith(height: 1.1)),
              const SizedBox(height: 2),
              Text(
                'Trợ lý dinh dưỡng AI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 12.5, color: _kMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Số lượt hỏi còn lại hôm nay — bấm để mở paywall (gói Free).
class _QuotaPill extends StatelessWidget {
  final int remaining;
  final int limit;
  final VoidCallback? onTap;

  const _QuotaPill({required this.remaining, required this.limit, this.onTap});

  @override
  Widget build(BuildContext context) {
    final out = remaining <= 0;
    final low = remaining <= 2;
    final fg = out ? _kError : (low ? const Color(0xFF92650A) : _kVioletInk);
    final bg = out
        ? const Color(0xFFFDECEC)
        : (low ? const Color(0xFFFBF2DC) : const Color(0xFFF0EAFB));
    return Semantics(
      button: onTap != null,
      label: 'Còn $remaining trên $limit lượt hỏi hôm nay',
      child: Tooltip(
        message: 'Lượt hỏi AI Coach hôm nay',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 16, color: fg),
                    const SizedBox(width: 3),
                    Text(
                      '$remaining/$limit',
                      style: GoogleFonts.inter(
                          fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Trạng thái rỗng — thẻ gợi ý mở đầu hội thoại ────────────────────────────

class _EmptyState extends StatelessWidget {
  final ValueChanged<String> onPickPrompt;
  final bool wide;
  const _EmptyState({required this.onPickPrompt, this.wide = false});

  Widget _card(int i) {
    final p = _kStarterPrompts[i];
    return _PromptCard(
      icon: _kPromptIcons[i % _kPromptIcons.length],
      label: p,
      onTap: () => onPickPrompt(p),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prompts = <Widget>[];
    if (wide) {
      // PC: lưới 2 cột.
      for (var i = 0; i < _kStarterPrompts.length; i += 2) {
        if (i > 0) prompts.add(const SizedBox(height: 12));
        prompts.add(Row(
          children: [
            Expanded(child: _card(i)),
            const SizedBox(width: 12),
            Expanded(
              child: i + 1 < _kStarterPrompts.length
                  ? _card(i + 1)
                  : const SizedBox.shrink(),
            ),
          ],
        ));
      }
    } else {
      for (var i = 0; i < _kStarterPrompts.length; i++) {
        if (i > 0) prompts.add(const SizedBox(height: 10));
        prompts.add(_card(i));
      }
    }

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, wide ? 28 : 24, 20, 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CoachAvatar(size: wide ? 88 : 76),
              SizedBox(height: wide ? 20 : 16),
              Text(
                'Chào bạn! Mình là AI Coach',
                textAlign: TextAlign.center,
                style: GoogleFonts.baloo2(
                    fontSize: wide ? 26 : 22,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                    height: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                'Hỏi mình về bữa ăn, mục tiêu và thói quen dinh dưỡng của bạn.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 14.5, color: _kMuted, height: 1.45),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    'GỢI Ý CÂU HỎI',
                    style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .8,
                        color: const Color(0xFF8B83A0)),
                  ),
                ),
              ),
              ...prompts,
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF9CA3AF)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'AI có thể sai sót và không thay thế tư vấn y tế.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF8B8F99)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PromptCard({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _kLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: const Color(0x1A6233C4),
        highlightColor: const Color(0x0D6233C4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0EAFB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: _kViolet),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                        fontSize: 14.5, fontWeight: FontWeight.w600, color: _kInk, height: 1.3),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: Color(0xFFA79FBA)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Bong bóng tin nhắn ───────────────────────────────────────────────────────

class _DateSeparator extends StatelessWidget {
  final DateTime date;
  const _DateSeparator({required this.date});

  String _label() {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Hôm nay';
    if (DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Hôm qua';
    }
    return DateFormat('dd/MM/yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFEDE8F5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _label(),
            style: GoogleFonts.inter(
                fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF6B6480)),
          ),
        ),
      ),
    );
  }
}

/// Nội dung trả lời của AI: văn bản thuần, dòng bắt đầu bằng "- " / "• " /
/// "* " được vẽ thành gạch đầu dòng (backend dặn Gemini không dùng markdown
/// phức tạp, chỉ gạch đầu dòng + xuống dòng).
class _RichReply extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _RichReply({required this.text, required this.style});

  static final _bullet = RegExp(r'^\s*[-•*]\s+');

  @override
  Widget build(BuildContext context) {
    final lines = text.trim().split('\n');
    final children = <Widget>[];
    var gap = false;
    for (final raw in lines) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        gap = true;
        continue;
      }
      if (children.isNotEmpty) {
        children.add(SizedBox(height: gap ? 10 : 4));
      }
      gap = false;
      final m = _bullet.firstMatch(line);
      if (m != null) {
        children.add(Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: (style.fontSize ?? 15) * .55, right: 10, left: 2),
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(color: Color(0xFF8257E0), shape: BoxShape.circle),
              ),
            ),
            Expanded(child: Text(line.substring(m.end), style: style)),
          ],
        ));
      } else {
        children.add(Text(line, style: style));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

class _MessageBubble extends StatelessWidget {
  final CoachMessage message;
  final VoidCallback? onRetry;
  final VoidCallback onCopy;
  const _MessageBubble({required this.message, required this.onCopy, this.onRetry});

  static final _body = GoogleFonts.inter(fontSize: 15, color: _kInk, height: 1.5);
  static final _meta = GoogleFonts.inter(fontSize: 12, color: _kMuted);

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == CoachRole.user;
    // PC: bong bóng không kéo dài quá 600px dù cửa sổ rất rộng.
    final maxW = math.min(MediaQuery.sizeOf(context).width * (isUser ? .78 : .82), 600.0);
    return isUser ? _user(maxW) : _assistant(maxW);
  }

  Widget _user(double maxW) {
    final failed = message.failed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: maxW),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              gradient: failed ? null : _kVioletGradient,
              color: failed ? const Color(0xFFFDECEC) : null,
              border: failed ? Border.all(color: const Color(0xFFF5B5B5)) : null,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
              boxShadow: failed
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0xFF6233C4).withValues(alpha: .22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Text(
              message.content,
              style: _body.copyWith(color: failed ? _kInk : Colors.white),
            ),
          ),
          const SizedBox(height: 4),
          if (failed)
            TextButton.icon(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: _kError,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text('Gửi lỗi · Thử lại',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                message.pending ? 'Đang gửi...' : DateFormat('HH:mm').format(message.createdAt),
                style: _meta,
              ),
            ),
        ],
      ),
    );
  }

  Widget _assistant(double maxW) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CoachAvatar(size: 30),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onLongPress: onCopy,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: maxW - 38),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: _kLine),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(20),
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0F2A1B4D),
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _RichReply(text: message.content, style: _body),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        'AI Coach · ${DateFormat('HH:mm').format(message.createdAt)}',
                        style: _meta,
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      onPressed: onCopy,
                      tooltip: 'Sao chép',
                      icon: const Icon(Icons.content_copy_rounded, size: 15),
                      color: const Color(0xFF8B83A0),
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        label: 'AI Coach đang soạn câu trả lời',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CoachAvatar(size: 30),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: _kLine),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 30, height: 10, child: _TypingDots()),
                  const SizedBox(width: 10),
                  Text('Đang soạn câu trả lời',
                      style: GoogleFonts.inter(fontSize: 13, color: _kMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(3, (i) {
            final t = (_ctrl.value + i * 0.2) % 1.0;
            final scale = 0.5 + 0.5 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
            return Opacity(
              opacity: 0.4 + 0.6 * scale,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF8257E0)),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Thay ô nhập khi đã hết lượt hỏi hôm nay.
class _LimitCard extends StatelessWidget {
  final bool isPro;
  final VoidCallback onUpgrade;
  const _LimitCard({required this.isPro, required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _kLine),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFDECEC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.hourglass_bottom_rounded, size: 20, color: _kError),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Đã hết lượt hỏi hôm nay',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.w700, color: _kInk)),
                  const SizedBox(height: 2),
                  Text(
                    isPro ? 'Lượt hỏi sẽ được làm mới vào ngày mai.' : 'Nâng cấp Pro để hỏi thêm ngay.',
                    style: GoogleFonts.inter(fontSize: 12.5, color: _kMuted),
                  ),
                ],
              ),
            ),
            if (!isPro) ...[
              const SizedBox(width: 10),
              NeuButton(
                onPressed: onUpgrade,
                tone: NeuTones.violet,
                width: 104,
                height: 44,
                depth: NeuDepth.m,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('Nâng cấp', style: NeuText.button16Ink.copyWith(fontSize: 15)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBody({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: GoogleFonts.inter(color: _kMuted, fontSize: 14)),
            const SizedBox(height: 16),
            NeuButton(
              onPressed: onRetry,
              tone: NeuTones.violetPink,
              width: 160,
              height: 46,
              child: Text('Thử lại', style: NeuText.button16Ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Đầu lịch sử chat khi gói Free không xem được tin cũ hơn.
class _HistoryLockedBanner extends StatelessWidget {
  final VoidCallback onUpgrade;

  const _HistoryLockedBanner({required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Material(
          color: const Color(0xFFF0EAFB),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onUpgrade,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_clock_rounded, size: 16, color: _kViolet),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: 'Tin nhắn cũ hơn đã được ẩn. ',
                            style: GoogleFonts.inter(fontSize: 13, color: _kMuted),
                          ),
                          TextSpan(
                            text: 'Xem với Pro',
                            style: GoogleFonts.inter(
                                fontSize: 13, fontWeight: FontWeight.w700, color: _kViolet),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
