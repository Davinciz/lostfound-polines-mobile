import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';

const _claimTypes = [
  'claim_new',
  'claim_accepted',
  'claim_rejected',
  'claim_withdrawn',
  'claim_returned',
];

RemoteMessage _chat(String id) => RemoteMessage(
  data: {'type': 'chat', 'conversation_id': id},
  notification: const RemoteNotification(title: 'Judul', body: 'Isi'),
);

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('Payload contract', () {
    for (final type in _claimTypes) {
      test('$type maps to claim details', () {
        final target = notificationTarget({
          'type': type,
          'claim_id': 'claim-1',
        });
        expect(target?.destination, NotificationDestination.claim);
        expect(target?.id, 'claim-1');
      });
    }
    test('chat maps to conversation', () {
      final target = notificationTarget({
        'type': 'chat',
        'conversation_id': 'chat-1',
      });
      expect(target?.destination, NotificationDestination.chat);
      expect(target?.id, 'chat-1');
    });
    test(
      'all known types reject missing, empty, whitespace and non-string IDs',
      () {
        for (final type in [..._claimTypes, 'chat']) {
          final key = type == 'chat' ? 'conversation_id' : 'claim_id';
          for (final id in [null, '', '  ', 12, true, <String>[]]) {
            expect(notificationTarget({'type': type, key: id}), isNull);
          }
          expect(notificationTarget({'type': type}), isNull);
        }
      },
    );
    test('unknown types and wrong ID key are ignored', () {
      for (final data in <Map<String, dynamic>>[
        {},
        {'type': 'claim', 'claim_id': 'c'},
        {'type': 'claim_future', 'claim_id': 'c'},
        {'type': 'other', 'conversation_id': 'c'},
        {'type': 'chat', 'claim_id': 'c'},
        {'type': 'claim_new', 'conversation_id': 'c'},
        {'type': 1, 'claim_id': 'c'},
      ]) {
        expect(notificationTarget(data), isNull);
      }
    });
  });

  group('Foreground suppression', () {
    test('only the currently visible conversation is suppressed', () {
      const chat = NotificationTarget(NotificationDestination.chat, 'chat-1');
      expect(
        shouldShowNotificationBanner(chat, activeConversationId: 'chat-1'),
        isFalse,
      );
      expect(
        shouldShowNotificationBanner(chat, activeConversationId: 'chat-2'),
        isTrue,
      );
      expect(shouldShowNotificationBanner(chat), isTrue);
      expect(shouldShowNotificationBanner(null), isFalse);
      const claim = NotificationTarget(NotificationDestination.claim, 'chat-1');
      expect(
        shouldShowNotificationBanner(claim, activeConversationId: 'chat-1'),
        isTrue,
      );
    });
    test('covered/disposed route cannot clear a different visible chat', () {
      final tracker = ActiveChatTracker();
      final first = Object();
      final second = Object();
      tracker.activate(first, 'chat-1');
      tracker.deactivate(first);
      expect(tracker.conversationId, isNull);
      tracker.activate(second, 'chat-2');
      tracker.deactivate(first);
      expect(tracker.conversationId, 'chat-2');
      tracker.deactivate(second);
      tracker.activate(first, 'chat-1');
      expect(tracker.conversationId, 'chat-1');
    });
  });

  group('App-scoped FCM lifecycle', () {
    late _Api api;
    late _Auth auth;
    late _Messaging messaging;
    late _Router router;
    late FcmService service;
    late UnreadBadgeNotifier unreadBadgeNotifier;
    var unreadLoadCount = 0;

    setUp(() {
      api = _Api();
      auth = _Auth(api);
      messaging = _Messaging();
      router = _Router(api, auth);
      unreadLoadCount = 0;
      unreadBadgeNotifier = UnreadBadgeNotifier(
        loadConversations: () async {
          unreadLoadCount++;
          return [];
        },
        isSessionActive: () =>
            auth.isAuthenticated && !auth.isLoggingOut,
      );
      service = FcmService(
        apiClient: api,
        auth: auth,
        router: router,
        unreadBadgeNotifier: unreadBadgeNotifier,
        messaging: messaging,
      );
      auth.attachSessionLifecycle(service);
    });
    tearDown(() async {
      service.dispose();
      unreadBadgeNotifier.dispose();
      await messaging.close();
      auth.dispose();
    });

    test(
      'initialize and logout-login keep one subscription per stream',
      () async {
        service.initialize();
        service.initialize();
        messaging.initial.complete(null);
        auth.updateUser(User(id: 'user-1'));
        service.authenticatedScreenReady();
        service.authenticatedScreenReady();
        await _flush();
        expect(messaging.permissionCalls, 1);
        expect(api.tokens.length, 1);
        auth.forceLogout();
        auth.updateUser(User(id: 'user-2'));
        service.authenticatedScreenReady();
        await _flush();
        expect(messaging.permissionCalls, 2);
        expect(messaging.listenCount, 3);
        messaging.opened.add(_chat('chat-1'));
        await _flush();
        expect(router.openedIds, ['chat-1']);
        service.dispose();
        expect(messaging.foreground.hasListener, isFalse);
        expect(messaging.opened.hasListener, isFalse);
        expect(messaging.refreshes.hasListener, isFalse);
      },
    );

    test(
      'permission failure and token upload failure do not break login',
      () async {
        messaging.permissionError = true;
        api.failUpload = true;
        service.initialize();
        messaging.initial.complete(null);
        auth.updateUser(User(id: 'user-1'));
        service.authenticatedScreenReady();
        await _flush();
        service.authenticatedScreenReady();
        messaging.opened.add(_chat('chat-1'));
        await _flush();
        expect(messaging.permissionCalls, 1);
        expect(api.tokens.length, 1);
        expect(router.openedIds, ['chat-1']);
      },
    );

    test(
      'initial and refreshed tokens upload only during authenticated sessions',
      () async {
        service.initialize();
        messaging.initial.complete(null);
        messaging.refreshes.add('dummy-before-login');
        await _flush();
        expect(api.tokens, isEmpty);
        auth.updateUser(User(id: 'user-1'));
        await _flush();
        messaging.refreshes.add('dummy-refreshed');
        await _flush();
        expect(api.tokens, ['dummy-initial', 'dummy-refreshed']);
        auth.forceLogout();
        messaging.refreshes.add('dummy-after-logout');
        await _flush();
        expect(api.tokens.length, 2);
      },
    );

    test(
      'cold tap waits for authentication and the first authenticated frame',
      () async {
        service.initialize();
        messaging.initial.complete(_chat('cold-chat'));
        await _flush();
        expect(router.openedIds, isEmpty);
        auth.updateUser(User(id: 'user-1'));
        await _flush();
        expect(router.openedIds, isEmpty);
        service.authenticatedScreenReady();
        await _flush();
        expect(router.openedIds, ['cold-chat']);
      },
    );

    test('cold tap while signed out is discarded instead of replayed on later login', () async {
      service.initialize();
      messaging.initial.complete(_chat('old-chat'));
      await _flush();
      auth.forceLogout();
      auth.updateUser(User(id: 'user-2'));
      service.authenticatedScreenReady();
      await _flush();
      expect(router.openedIds, isEmpty);
    });

    test(
      'late initial message cannot replay after signed-out auth completes',
      () async {
        service.initialize();
        auth.forceLogout();
        auth.updateUser(User(id: 'user-2'));
        service.authenticatedScreenReady();
        messaging.initial.complete(_chat('old-chat'));
        await _flush();
        expect(router.openedIds, isEmpty);
      },
    );

    test(
      'refreshed token wins over a delayed initial getToken response',
      () async {
        messaging.pendingToken = Completer<String?>();
        service.initialize();
        messaging.initial.complete(null);
        auth.updateUser(User(id: 'user-1'));
        await _flush();
        messaging.refreshes.add('dummy-newer');
        await _flush();
        messaging.pendingToken!.complete('dummy-older');
        await _flush();
        expect(api.tokens, ['dummy-newer']);
      },
    );

    test('foreground message shows a banner without navigating; same chat is suppressed', () async {
      service.initialize();
      messaging.initial.complete(null);
      auth.updateUser(User(id: 'user-1'));
      service.authenticatedScreenReady();
      final owner = Object();
      activeChatTracker.activate(owner, 'visible-chat');
      messaging.foreground.add(_chat('visible-chat'));
      messaging.foreground.add(_chat('other-chat'));
      await _flush();
      activeChatTracker.deactivate(owner);
      expect(router.bannerIds, ['other-chat']);
      expect(router.openedIds, isEmpty);
      final guard = router.lastSessionGuard!;
      auth.forceLogout();
      expect(guard(), isFalse);
      messaging.opened.add(_chat('ignored-chat'));
      await _flush();
      expect(router.openedIds, isEmpty);
    });

    test('foreground chat notification refreshes the unread badge', () async {
      service.initialize();
      messaging.initial.complete(null);
      auth.updateUser(User(id: 'user-1'));
      service.authenticatedScreenReady();

      messaging.foreground.add(_chat('chat-1'));
      await _flush();

      expect(unreadLoadCount, 1);
    });
  });
}

class _Api extends ApiClient {
  final List<String> tokens = [];
  bool failUpload = false;

  @override
  Future<FcmAuth?> captureFcmAuth() async => FcmAuth('dummy-notification-auth');

  @override
  Future<void> updateFcmToken(
    String fcmToken, {
    FcmAuth? auth,
    CancelToken? cancelToken,
  }) async {
    tokens.add(fcmToken);
    if (failUpload) throw Exception('Upload unavailable');
  }
}

class _Auth extends AuthProvider {
  _Auth(super.apiClient);
}

class _Messaging implements FcmMessagingSource {
  int listenCount = 0;
  int permissionCalls = 0;
  bool permissionError = false;
  final initial = Completer<RemoteMessage?>();
  Completer<String?>? pendingToken;
  late final foreground = StreamController<RemoteMessage>.broadcast(
    onListen: () => listenCount++,
  );
  late final opened = StreamController<RemoteMessage>.broadcast(
    onListen: () => listenCount++,
  );
  late final refreshes = StreamController<String>.broadcast(
    onListen: () => listenCount++,
  );

  @override
  Stream<RemoteMessage> get foregroundMessages => foreground.stream;
  @override
  Stream<RemoteMessage> get openedMessages => opened.stream;
  @override
  Stream<String> get tokenRefreshes => refreshes.stream;
  @override
  Future<RemoteMessage?> getInitialMessage() => initial.future;
  @override
  Future<String?> getToken() async => pendingToken?.future ?? 'dummy-initial';
  @override
  Future<void> configureForeground() async {}
  @override
  Future<void> requestPermission() async {
    permissionCalls++;
    if (permissionError) throw Exception('Permission unavailable');
  }

  Future<void> close() async {
    await foreground.close();
    await opened.close();
    await refreshes.close();
  }
}

class _Router extends NotificationRouter {
  _Router(ApiClient api, AuthProvider auth)
    : super(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      );

  final List<String> openedIds = [];
  final List<String> bannerIds = [];
  bool Function()? lastSessionGuard;

  @override
  Future<void> open(
    NotificationTarget target, {
    required bool Function() isCurrentSession,
  }) async {
    if (isCurrentSession()) openedIds.add(target.id);
  }

  @override
  void showForeground({
    required NotificationTarget target,
    required String title,
    required String body,
    required bool Function() isCurrentSession,
  }) {
    if (isCurrentSession()) bannerIds.add(target.id);
    lastSessionGuard = isCurrentSession;
  }

  @override
  void dismissBanner() {}
}
