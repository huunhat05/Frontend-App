import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/app_messages.dart';
import '../../data/models/api_response.dart';
import '../../data/models/coach_message.dart';
import '../../providers/home_provider.dart';
import '../../providers/coach_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../theme/app_colors.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/coach/coach_empty_state.dart';
import '../../widgets/coach/coach_header.dart';
import '../../widgets/coach/coach_messages.dart';
import '../../widgets/coach/coach_status.dart';
import '../../widgets/coach/coach_style.dart';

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
    AppToast.success(context, AppMessages.coachAnswerCopied);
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
      _showSnack(AppMessages.genericError);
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
      icon: const Icon(Icons.more_vert_rounded, color: CoachStyle.ink),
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
              const Icon(Icons.delete_outline_rounded, size: 20, color: CoachStyle.error),
              const SizedBox(width: 10),
              Text('Xoá lịch sử trò chuyện',
                  style: GoogleFonts.inter(fontSize: 14, color: CoachStyle.ink)),
            ],
          ),
        ),
      ],
    );

    final quota = state == null
        ? null
        : CoachQuotaPill(
            remaining: state.remainingToday,
            limit: state.dailyLimit,
            onTap: isPro ? null : () => showPaywall(context, PaywallReason.coachLimit),
          );

    return Scaffold(
      backgroundColor: CoachStyle.bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        toolbarHeight: 64,
        titleSpacing: 16,
        shape: const Border(bottom: BorderSide(color: CoachStyle.line)),
        title: const CoachTitle(),
        actions: [
          if (quota != null) quota,
          menu,
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: asyncState.when(
          loading: () => const Center(child: CircularProgressIndicator(color: CoachStyle.violet)),
          error: (e, _) => CoachErrorBody(
            message: e is ApiException ? e.friendlyMessage : AppMessages.loadChatHistoryFailed,
            onRetry: () => ref.invalidate(coachChatNotifierProvider),
          ),
          data: (state) => _buildChat(state, isPro: isPro),
        ),
      ),
    );
  }

  Widget _buildChat(CoachChatState state, {required bool isPro}) {
    final bottom = state.limitReached
        ? CoachLimitCard(
            isPro: isPro,
            onUpgrade: () => showPaywall(context, PaywallReason.coachLimit),
          )
        : _buildInputBar(state);

    if (state.messages.isEmpty) {
      return Column(
        children: [
          Expanded(child: CoachEmptyState(onPickPrompt: _send)),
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
                return const CoachTypingIndicator();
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
                    if (showDate) CoachDateSeparator(date: msg.createdAt),
                    CoachMessageBubble(
                      message: msg,
                      onRetry: msg.failed ? () => _retry(msg) : null,
                      onCopy: () => _copy(msg.content),
                    ),
                  ],
                );
              }
              // Gói Free: tin cũ hơn N ngày bị ẩn → dòng mời nâng cấp ở đầu lịch sử.
              if (state.historyLocked) {
                return CoachHistoryLockedBanner(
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
                    child: CircularProgressIndicator(strokeWidth: 2, color: CoachStyle.violet),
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
                color: focused ? const Color(0xFFA78BFA) : CoachStyle.line,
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
                      cursorColor: CoachStyle.violet,
                      style: GoogleFonts.inter(fontSize: 15, height: 1.45, color: CoachStyle.ink),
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
