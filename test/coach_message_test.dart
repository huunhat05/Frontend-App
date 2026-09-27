import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/coach_message.dart';

void main() {
  group('CoachMessage.fromJson', () {
    test('parses USER and ASSISTANT roles', () {
      final user = CoachMessage.fromJson({
        'id': 'u1',
        'role': 'USER',
        'content': 'Tối nay nên ăn gì?',
        'createdAt': '2026-09-27T12:00:00',
      });
      final assistant = CoachMessage.fromJson({
        'id': 'a1',
        'role': 'ASSISTANT',
        'content': '- Ức gà áp chảo\n- Rau củ hấp',
        'createdAt': '2026-09-27T12:00:05',
      });

      expect(user.role, CoachRole.user);
      expect(user.content, 'Tối nay nên ăn gì?');
      expect(assistant.role, CoachRole.assistant);
      expect(assistant.content, contains('- Ức gà'));
      expect(user.failed, isFalse);
      expect(user.pending, isFalse);
    });

    test('copyWith toggles local-only failed/pending flags', () {
      final base = CoachMessage(
        id: 'local-1',
        role: CoachRole.user,
        content: 'hi',
        createdAt: DateTime(2026, 1, 1),
      );
      final failed = base.copyWith(failed: true, pending: false);
      expect(failed.failed, isTrue);
      expect(failed.pending, isFalse);
      expect(failed.id, base.id);
    });
  });

  group('CoachMessagesPage.fromJson', () {
    test('parses items old->new plus pagination/quota metadata', () {
      final page = CoachMessagesPage.fromJson({
        'items': [
          {'id': '1', 'role': 'USER', 'content': 'a', 'createdAt': '2026-09-27T12:00:00'},
          {'id': '2', 'role': 'ASSISTANT', 'content': 'b', 'createdAt': '2026-09-27T12:00:01'},
        ],
        'hasMore': true,
        'remainingToday': 17,
        'dailyLimit': 20,
      });

      expect(page.items, hasLength(2));
      expect(page.items.first.id, '1');
      expect(page.hasMore, isTrue);
      expect(page.remainingToday, 17);
      expect(page.dailyLimit, 20);
    });

    test('tolerates missing fields', () {
      final page = CoachMessagesPage.fromJson(const {});
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
      expect(page.remainingToday, 0);
      expect(page.dailyLimit, 0);
    });
  });

  group('SendCoachMessageResult.fromJson', () {
    test('parses both messages + remainingToday', () {
      final result = SendCoachMessageResult.fromJson({
        'userMessage': {'id': 'u1', 'role': 'USER', 'content': 'hi', 'createdAt': '2026-09-27T12:00:00'},
        'assistantMessage': {
          'id': 'a1',
          'role': 'ASSISTANT',
          'content': 'chào bạn',
          'createdAt': '2026-09-27T12:00:01',
        },
        'remainingToday': 16,
      });

      expect(result.userMessage.role, CoachRole.user);
      expect(result.assistantMessage.role, CoachRole.assistant);
      expect(result.remainingToday, 16);
    });
  });
}
