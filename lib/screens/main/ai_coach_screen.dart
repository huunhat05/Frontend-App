import 'package:flutter/material.dart';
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
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/app_toast.dart';

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

const _kStarterPrompts = [
  'Hôm nay tôi ăn ổn không?',
  'Tối nay nên ăn gì?',
  'Tuần này tôi ăn uống thế nào?',
  'Làm sao để ăn đủ protein?',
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

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Text('AI Coach', style: NeuText.heading18),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
            onSelected: (v) {
              if (v == 'clear') _confirmClear();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'clear', child: Text('Xoá lịch sử trò chuyện')),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        // Màn rộng: khung chat căn giữa, tối đa 820px (mobile không đổi).
        child: MaxWidthBox(
          maxWidth: 820,
          child: asyncState.when(
          loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFA78BFA))),
          error: (e, _) => _ErrorBody(
            message: e is ApiException ? e.friendlyMessage : 'Không tải được lịch sử trò chuyện.',
            onRetry: () => ref.invalidate(coachChatNotifierProvider),
          ),
          data: (state) => _buildChat(state),
          ),
        ),
      ),
    );
  }

  Widget _buildChat(CoachChatState state) {
    if (state.messages.isEmpty) {
      return _EmptyState(onPickPrompt: _send);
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            itemCount: reversedMessages.length +
                (state.sending ? 1 : 0) +
                (state.loadingMore || state.historyLocked ? 1 : 0),
            itemBuilder: (context, i) {
              if (state.sending && i == 0) {
                return const _TypingIndicator();
              }
              final offset = state.sending ? 1 : 0;
              if (i - offset < reversedMessages.length) {
                final msg = reversedMessages[i - offset];
                return _MessageBubble(
                  message: msg,
                  onRetry: msg.failed ? () => _retry(msg) : null,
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
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFA78BFA)),
                  ),
                ),
              );
            },
          ),
        ),
        _buildQuotaLine(state),
        _buildInputBar(state),
      ],
    );
  }

  Widget _buildQuotaLine(CoachChatState state) {
    final isPro = ref.watch(entitlementsProvider).valueOrNull?.isPro ?? false;
    final text = Text(
      state.limitReached
          ? 'Bạn đã dùng hết lượt hỏi AI Coach hôm nay'
          : 'Còn ${state.remainingToday}/${state.dailyLimit} lượt hôm nay',
      style: GoogleFonts.inter(
        fontSize: 11,
        color: state.limitReached ? const Color(0xFFB91C1C) : _kMuted,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: Row(
        children: [
          Flexible(child: text),
          // Gói Free sắp/đã hết lượt → lối tắt nâng cấp ngay cạnh số lượt.
          if (!isPro && state.remainingToday <= 2)
            GestureDetector(
              onTap: () => showPaywall(context, PaywallReason.coachLimit),
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  'Nâng cấp Pro',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF7C3AED),
                    decoration: TextDecoration.underline,
                    decorationColor: const Color(0xFF7C3AED),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInputBar(CoachChatState state) {
    final enabled = !state.limitReached && !state.sending;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: NeuInsetShell(
              main: true,
              height: null, // co giãn 1→4 dòng
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: TextField(
                controller: _inputCtrl,
                enabled: enabled,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                keyboardType: TextInputType.multiline,
                cursorColor: const Color(0xFF7B5EA7),
                style: GoogleFonts.inter(fontSize: 14, height: 1.4, color: _kInk),
                decoration: neuBareInputDecoration(
                  hintText: enabled ? 'Hỏi AI Coach...' : 'Đã hết lượt hỏi hôm nay',
                  hintStyle: GoogleFonts.inter(fontSize: 14, height: 1.4, color: const Color(0xFFB8BEC8)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          NeuIconButton(
            icon: Icons.send_rounded,
            size: 48,
            tone: NeuTones.violetPink,
            iconColor: const Color(0xFF5826A8),
            onPressed: enabled ? () => _send() : null,
          ),
        ],
      ),
    );
  }
}

// ─── Trạng thái rỗng — chip gợi ý mở đầu hội thoại ───────────────────────────

class _EmptyState extends StatelessWidget {
  final ValueChanged<String> onPickPrompt;
  const _EmptyState({required this.onPickPrompt});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFFA78BFA), Color(0xFF818CF8)]),
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              'Chào bạn! Mình là AI Coach dinh dưỡng',
              textAlign: TextAlign.center,
              style: GoogleFonts.baloo2(fontSize: 16, fontWeight: FontWeight.w700, color: _kInk),
            ),
            const SizedBox(height: 6),
            Text(
              'Hỏi mình bất cứ điều gì về chế độ ăn, mục tiêu dinh dưỡng của bạn nhé.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13, color: _kMuted),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _kStarterPrompts
                  .map((p) => NeuChip(onTap: () => onPickPrompt(p), child: Text(p, style: NeuText.chip12Ink)))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Bong bóng tin nhắn ───────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final CoachMessage message;
  final VoidCallback? onRetry;
  const _MessageBubble({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == CoachRole.user;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isUser ? const Color(0xFFE6D9F5) : const Color(0xFFF6F4FB),
        border: isUser ? null : Border.all(color: const Color(0xFFE9E4F3)),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isUser ? 16 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 16),
        ),
      ),
      child: Text(
        message.content,
        style: GoogleFonts.inter(fontSize: 13.5, color: _kInk, height: 1.4),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [bubble],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (message.failed) ...[
                const Icon(Icons.error_outline_rounded, size: 13, color: Color(0xFFB91C1C)),
                const SizedBox(width: 3),
                GestureDetector(
                  onTap: onRetry,
                  child: Text(
                    'Thử lại',
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFB91C1C)),
                  ),
                ),
              ] else if (message.pending) ...[
                Text('Đang gửi...', style: GoogleFonts.inter(fontSize: 10.5, color: _kMuted)),
              ] else ...[
                Text(DateFormat('HH:mm').format(message.createdAt),
                    style: GoogleFonts.inter(fontSize: 10.5, color: _kMuted)),
              ],
            ],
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F4FB),
              border: Border.all(color: const Color(0xFFE9E4F3)),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: const SizedBox(
              width: 28,
              height: 12,
              child: _TypingDots(),
            ),
          ),
        ],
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
                width: 6,
                height: 6,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFA78BFA)),
              ),
            );
          }),
        );
      },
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
          color: const Color(0xFFF6F0FF),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onUpgrade,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_clock_rounded, size: 16, color: Color(0xFF7C3AED)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: 'Tin nhắn cũ hơn đã được ẩn. ',
                          style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
                        ),
                        TextSpan(
                          text: 'Xem với Pro',
                          style: GoogleFonts.inter(
                              fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF7C3AED)),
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
    );
  }
}
