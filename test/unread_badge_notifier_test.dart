import 'dart:async';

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
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(notifier.count, 1);

      conversations = [_conversation(4), _conversation(2)];
      await notifier.refresh();
      expect(notifier.count, 6);
    });

    test('refresh does not load conversations without an active session', () async {
      var isSessionActive = false;
      var loads = 0;
      final notifier = UnreadBadgeNotifier(
        loadConversations: () async {
          loads++;
          return [_conversation(1)];
        },
        isSessionActive: () => isSessionActive,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(loads, 0);
      expect(notifier.count, isNull);

      isSessionActive = true;
      notifier.startSession();
      await notifier.refresh();
      expect(loads, 1);
      expect(notifier.count, 1);
    });

    test('failed refresh retains the last count', () async {
      var shouldFail = false;
      final notifier = UnreadBadgeNotifier(
        loadConversations: () async {
          if (shouldFail) throw Exception('network unavailable');
          return [_conversation(7)];
        },
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(notifier.count, 7);

      shouldFail = true;
      await notifier.refresh();
      expect(notifier.count, 7);
    });

    test('reset ignores a request that completes for the previous session', () async {
      final response = Completer<List<Conversation>>();
      final notifier = UnreadBadgeNotifier(
        loadConversations: () => response.future,
        isSessionActive: () => true,
      )..updateCount(5);
      addTearDown(notifier.dispose);
      var notificationsAfterReset = 0;

      final refresh = notifier.refresh();
      notifier.addListener(() => notificationsAfterReset++);
      notifier.reset();
      final notificationCount = notificationsAfterReset;
      response.complete([_conversation(9)]);
      await refresh;

      expect(notifier.count, isNull);
      expect(notificationsAfterReset, notificationCount);
    });

    test('coalesced refreshes use one follow-up per active request', () async {
      final responses = <Completer<List<Conversation>>>[];
      final notifier = UnreadBadgeNotifier(
        loadConversations: () {
          final response = Completer<List<Conversation>>();
          responses.add(response);
          return response.future;
        },
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      final first = notifier.refresh();
      final coalesced = notifier.refresh();
      notifier.refresh();
      expect(identical(first, coalesced), isTrue);
      expect(responses, hasLength(1));

      responses.first.complete([_conversation(1)]);
      await Future<void>.delayed(Duration.zero);
      expect(responses, hasLength(2));
      notifier.refresh();
      notifier.refresh();
      expect(responses, hasLength(2));

      responses[1].complete([_conversation(4)]);
      await Future<void>.delayed(Duration.zero);
      expect(responses, hasLength(3));
      responses[2].complete([_conversation(6)]);
      await first;

      expect(notifier.count, 6);
      expect(responses, hasLength(3));
    });

    test('endSession cancels a queued follow-up request', () async {
      final responses = <Completer<List<Conversation>>>[];
      final notifier = UnreadBadgeNotifier(
        loadConversations: () {
          final response = Completer<List<Conversation>>();
          responses.add(response);
          return response.future;
        },
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      final refresh = notifier.refresh();
      notifier.refresh();
      notifier.endSession();
      responses.first.complete([_conversation(3)]);
      await refresh;

      expect(responses, hasLength(1));
      expect(notifier.count, isNull);
    });

    test('a stale request cannot overwrite a newer session response', () async {
      final responses = <Completer<List<Conversation>>>[];
      final notifier = UnreadBadgeNotifier(
        loadConversations: () {
          final response = Completer<List<Conversation>>();
          responses.add(response);
          return response.future;
        },
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      final staleRefresh = notifier.refresh();
      notifier.startSession();
      final latestRefresh = notifier.refresh();
      responses[1].complete([_conversation(8)]);
      await latestRefresh;
      responses[0].complete([_conversation(2)]);
      await staleRefresh;

      expect(notifier.count, 8);
    });

    test('a newer count prevents an older request from overwriting it', () async {
      final response = Completer<List<Conversation>>();
      final notifier = UnreadBadgeNotifier(
        loadConversations: () => response.future,
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      final refresh = notifier.refresh();
      notifier.updateCount(8);
      response.complete([_conversation(2)]);
      await refresh;

      expect(notifier.count, 8);
    });

    test('a failed first refresh after account change keeps badge hidden', () async {
      var account = 'A';
      final notifier = UnreadBadgeNotifier(
        loadConversations: () async {
          if (account == 'B') throw Exception('network unavailable');
          return [_conversation(6)];
        },
        isSessionActive: () => true,
      );
      addTearDown(notifier.dispose);

      await notifier.refresh();
      expect(notifier.count, 6);

      account = 'B';
      notifier.reset();
      await notifier.refresh();

      expect(notifier.count, isNull);
      expect(formatUnreadBadgeCount(notifier.count), isNull);
    });
  });
}
