import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';

Conversation _conversation(int unreadCount) => Conversation(
  id: 'conversation',
  otherUser: User(id: 'user', name: 'Pengguna', email: 'demo8@example.test'),
  unreadCount: unreadCount,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  group('Unread badge count', () {
    test('sums unread messages across conversations', () {
      expect(sumUnreadCounts([_conversation(2), _conversation(3)]), 5);
    });

    test('formats the maximum count and overflow label', () {
      expect(formatUnreadBadgeCount(99), '99');
      expect(formatUnreadBadgeCount(100), '99+');
    });

    test('zero hides the badge', () {
      expect(formatUnreadBadgeCount(0), isNull);
    });
  });

  group('UnreadBadgeNotifier', () {
    test('refresh updates the count from the latest conversation data', () async {
      var conversations = [_conversation(1)];
      final notifier = UnreadBadgeNotifier(
        loadConversations: () async => conversations,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(notifier.count, 1);

      conversations = [_conversation(4), _conversation(2)];
      await notifier.refresh();
      expect(notifier.count, 6);
    });

    test('failed refresh retains the last count', () async {
      var shouldFail = false;
      final notifier = UnreadBadgeNotifier(
        loadConversations: () async {
          if (shouldFail) throw Exception('network unavailable');
          return [_conversation(7)];
        },
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(notifier.count, 7);

      shouldFail = true;
      await notifier.refresh();
      expect(notifier.count, 7);
    });
  });
}
