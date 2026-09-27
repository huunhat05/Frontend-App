import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/demo/demo_repositories.dart';
import '../data/models/api_response.dart';
import '../data/models/coach_message.dart';
import '../data/repositories/coach_repository.dart';
import 'auth_provider.dart';
import 'demo_provider.dart';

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

  const CoachChatState({
    this.messages = const [],
    this.hasMore = false,
    this.loadingMore = false,
    this.sending = false,
    this.remainingToday = 0,
    this.dailyLimit = 0,
  });

  bool get limitReached => remainingToday <= 0;

  CoachChatState copyWith({
    List<CoachMessage>? messages,
    bool? hasMore,
    bool? loadingMore,
    bool? sending,
    int? remainingToday,
    int? dailyLimit,
  }) {
    return CoachChatState(
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      sending: sending ?? this.sending,
      remainingToday: remainingToday ?? this.remainingToday,
      dailyLimit: dailyLimit ?? this.dailyLimit,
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
    final repo = ref.read(coachRepositoryProvider);
    final page = await repo.getMessages(limit: _kPageLimit);
    return CoachChatState(
      messages: page.items,
      hasMore: page.hasMore,
      remainingToday: page.remainingToday,
      dailyLimit: page.dailyLimit,
    );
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
  Future<void> send(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final current = state.valueOrNull;
    if (current == null || current.sending || current.limitReached) return;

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
      if (latest == null) return;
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
    } on ApiException catch (e) {
      _markFailed(localId, limitExceeded: e.code == 'ai_coach_limit_exceeded');
    } catch (_) {
      _markFailed(localId);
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
  Future<void> retry(CoachMessage failedMessage) async {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        messages:
            current.messages.where((m) => m.id != failedMessage.id).toList(),
      ),
    );
    await send(failedMessage.content);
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
