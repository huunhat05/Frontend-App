import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/api_response.dart';
import '../data/models/coach_message.dart';
import '../data/repositories/coach_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';
import 'subscription_provider.dart';

part 'coach_provider.g.dart';

// ── Repository provider ────────────────────────────────────────────────────────

final coachRepositoryProvider = Provider<CoachRepository>((ref) {
  if (ref.watch(demoSessionProvider)) {
    return DemoCoachRepository(ref.watch(demoStoreProvider));
  }
  final apiClient = ref.read(apiClientProvider);
  return DioCoachRepository(apiClient);
});

const _kPageLimit = 30;

// ── State ─────────────────────────────────────────────────────────────────────

class CoachChatState {
  /// Tin nhắn sắp xếp CŨ → MỚI (kể cả bubble optimistic đang chờ/gửi lỗi).
  final List<CoachMessage> messages;
  final bool hasMore;
  final bool loadingMore;

  /// true khi đang chờ phản hồi AI cho tin nhắn mới nhất (hiện typing indicator).
  final bool sending;
  final int remainingToday;
  final int dailyLimit;

  /// true khi tin cũ hơn bị ẩn do gói Free (xem CoachMessagesPage.historyLocked).
  final bool historyLocked;

  const CoachChatState({
    this.messages = const [],
    this.hasMore = false,
    this.loadingMore = false,
    this.sending = false,
    this.remainingToday = 0,
    this.dailyLimit = 0,
    this.historyLocked = false,
  });

  bool get limitReached => remainingToday <= 0;

  CoachChatState copyWith({
    List<CoachMessage>? messages,
    bool? hasMore,
    bool? loadingMore,
    bool? sending,
    int? remainingToday,
    int? dailyLimit,
    bool? historyLocked,
  }) {
    return CoachChatState(
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      sending: sending ?? this.sending,
      remainingToday: remainingToday ?? this.remainingToday,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      historyLocked: historyLocked ?? this.historyLocked,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

@riverpod
class CoachChatNotifier extends _$CoachChatNotifier {
  int _localIdSeq = 0;
  String _nextLocalId() => 'local-${DateTime.now().microsecondsSinceEpoch}-${_localIdSeq++}';

  @override
  Future<CoachChatState> build() async {
    // Đổi gói (vd. Free -> Pro sau thanh toán) thì tải lại quota + lịch sử,
    // tránh giữ cờ hết lượt / historyLocked của gói cũ.
    ref.listen(entitlementsProvider, (prev, next) {
      final before = prev?.valueOrNull?.plan;
      final after = next.valueOrNull?.plan;
      if (before != null && after != null && before != after) {
        _reloadAfterPlanChange();
      }
    });
    final repo = ref.read(coachRepositoryProvider);
    final page = await repo.getMessages(limit: _kPageLimit);
    return CoachChatState(
      messages: page.items,
      hasMore: page.hasMore,
      remainingToday: page.remainingToday,
      dailyLimit: page.dailyLimit,
      historyLocked: page.historyLocked,
    );
  }

  /// Tải lại trang tin mới nhất ngầm (không hiện loading) khi gói thay đổi.
  /// Giữ bubble đang gửi/lỗi; lỗi mạng thì giữ state cũ.
  Future<void> _reloadAfterPlanChange() async {
    try {
      final page = await ref.read(coachRepositoryProvider).getMessages(limit: _kPageLimit);
      final latest = state.valueOrNull;
      if (latest == null) return;
      final local = latest.messages.where((m) => m.pending || m.failed).toList();
      state = AsyncData(
        latest.copyWith(
          messages: [...page.items, ...local],
          hasMore: page.hasMore,
          loadingMore: false,
          remainingToday: page.remainingToday,
          dailyLimit: page.dailyLimit,
          historyLocked: page.historyLocked,
        ),
      );
    } catch (_) {}
  }

  /// Tải thêm tin nhắn cũ hơn (cuộn lên) — prepend vào đầu danh sách.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.loadingMore) return;
    if (current.messages.isEmpty) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final repo = ref.read(coachRepositoryProvider);
      final oldestId = current.messages.first.id;
      final page = await repo.getMessages(before: oldestId, limit: _kPageLimit);
      final latest = state.valueOrNull ?? current;
      state = AsyncData(
        latest.copyWith(
          messages: [...page.items, ...latest.messages],
          hasMore: page.hasMore,
          historyLocked: page.historyLocked,
          loadingMore: false,
        ),
      );
    } catch (_) {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.copyWith(loadingMore: false));
    }
  }

  /// Gửi tin nhắn — thêm bubble optimistic ngay, hiện typing indicator trong
  /// lúc chờ, rồi thay bằng phản hồi thật hoặc đánh dấu lỗi để user "Thử lại".
  /// Trả về true nếu bị chặn vì hết lượt hôm nay (UI mở paywall).
  Future<bool> send(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return false;
    final current = state.valueOrNull;
    if (current == null || current.sending) return false;
    if (current.limitReached) return true;

    final localId = _nextLocalId();
    final optimistic = CoachMessage(
      id: localId,
      role: CoachRole.user,
      content: trimmed,
      createdAt: DateTime.now(),
      pending: true,
    );
    state = AsyncData(
      current.copyWith(
        messages: [...current.messages, optimistic],
        sending: true,
      ),
    );

    try {
      final repo = ref.read(coachRepositoryProvider);
      final result = await repo.sendMessage(trimmed);
      final latest = state.valueOrNull;
      if (latest == null) return false;
      final messages = latest.messages
          .where((m) => m.id != localId)
          .toList()
        ..add(result.userMessage)
        ..add(result.assistantMessage);
      state = AsyncData(
        latest.copyWith(
          messages: messages,
          sending: false,
          remainingToday: result.remainingToday,
        ),
      );
      return false;
    } on ApiException catch (e) {
      final limited = e.code == 'ai_coach_limit_exceeded';
      _markFailed(localId, limitExceeded: limited);
      return limited;
    } catch (_) {
      _markFailed(localId);
      return false;
    }
  }

  void _markFailed(String localId, {bool limitExceeded = false}) {
    final latest = state.valueOrNull;
    if (latest == null) return;
    final messages = [
      for (final m in latest.messages)
        if (m.id == localId) m.copyWith(pending: false, failed: true) else m,
    ];
    state = AsyncData(
      latest.copyWith(
        messages: messages,
        sending: false,
        remainingToday: limitExceeded ? 0 : latest.remainingToday,
      ),
    );
  }

  /// Thử gửi lại một tin nhắn đã lỗi — xoá bubble lỗi rồi gửi lại nội dung.
  Future<bool> retry(CoachMessage failedMessage) async {
    final current = state.valueOrNull;
    if (current == null) return false;
    state = AsyncData(
      current.copyWith(
        messages:
            current.messages.where((m) => m.id != failedMessage.id).toList(),
      ),
    );
    return send(failedMessage.content);
  }

  /// Xoá toàn bộ lịch sử chat (sau khi user xác nhận ở dialog).
  Future<void> clearHistory() async {
    final repo = ref.read(coachRepositoryProvider);
    await repo.clearHistory();
    final current = state.valueOrNull;
    state = AsyncData(
      (current ?? const CoachChatState()).copyWith(
        messages: const [],
        hasMore: false,
      ),
    );
  }
}
