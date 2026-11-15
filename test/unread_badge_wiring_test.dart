import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/main.dart' as app;
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _BadgeApiClient extends ApiClient {
  int unreadCount = 0;
  bool failConversations = false;
  Completer<List<Conversation>>? pendingConversations;
  final List<bool> archivedRequests = [];

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    archivedRequests.add(archived);
    if (failConversations) throw StateError('offline');
    final pending = pendingConversations;
    if (pending != null) return pending.future;
    return [
      Conversation(
        id: 'conversation',
        otherUser: User(id: 'user', name: 'Pengguna'),
        unreadCount: unreadCount,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ];
  }

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async => PaginatedResponse(
    data: const [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async => PaginatedResponse(
    data: const [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );
}

void main() {
  testWidgets('main badge wiring reads active conversations and renders counts', (
    tester,
  ) async {
    final api = _BadgeApiClient();
    final contextKey = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider<UnreadBadgeNotifier>(
        create: (_) => app.createUnreadBadgeNotifier(api),
        child: MaterialApp(
          home: Builder(
            key: contextKey,
            builder: (context) => Scaffold(
              bottomNavigationBar: Consumer<UnreadBadgeNotifier>(
                builder: (context, notifier, _) => AppBottomNav(
                  selectedIndex: 0,
                  unreadCount: notifier.count,
                  onSelect: (_) {},
                  onReport: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final notifier = tester.element(find.byKey(contextKey)).read<UnreadBadgeNotifier>();
    await notifier.refresh();
    await tester.pump();

    expect(api.archivedRequests, [false]);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Badge && widget.isLabelVisible,
      ),
      findsNothing,
    );

    api.unreadCount = 100;
    await notifier.refresh();
    await tester.pump();

    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('main tab refreshes unread badge when app resumes', (tester) async {
    final api = _BadgeApiClient();
    final auth = AuthProvider(api);
    final fcm = FcmService(
      apiClient: api,
      auth: auth,
      router: NotificationRouter(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      ),
      unreadBadgeNotifier: app.createUnreadBadgeNotifier(api),
      enabled: false,
    );
    addTearDown(auth.dispose);
    addTearDown(fcm.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>(
            create: (_) => app.createUnreadBadgeNotifier(api),
          ),
          Provider<ChatService>(
            create: (_) => ChatService(api),
            dispose: (_, service) => service.dispose(),
          ),
          Provider<FcmService>.value(value: fcm),
        ],
        child: const MaterialApp(home: MainTabScreen(initialIndex: 2)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('99+'), findsNothing);
    final previousActiveCalls = api.archivedRequests.where((value) => !value).length;
    api.unreadCount = 100;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(
      api.archivedRequests.where((value) => !value).length,
      previousActiveCalls + 1,
    );
    expect(find.text('99+'), findsOneWidget);
  });

  test('real badge wiring hides account A count when account B fetch fails', () async {
    final api = _BadgeApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'account-a'));
    final unreadBadge = app.createUnreadBadgeNotifier(api);
    final fcm = FcmService(
      apiClient: api,
      auth: auth,
      router: NotificationRouter(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      ),
      unreadBadgeNotifier: unreadBadge,
      enabled: false,
    );
    auth.attachSessionLifecycle(fcm);
    addTearDown(auth.dispose);
    addTearDown(unreadBadge.dispose);
    addTearDown(fcm.dispose);

    api.unreadCount = 5;
    await unreadBadge.refresh();
    expect(unreadBadge.count, 5);

    api.failConversations = true;
    auth.updateUser(User(id: 'account-b'));
    expect(unreadBadge.count, isNull);
    await unreadBadge.refresh();

    expect(unreadBadge.count, isNull);
  });

  test('real badge wiring ignores a pending account A request after account switch', () async {
    final api = _BadgeApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'account-a'));
    final unreadBadge = app.createUnreadBadgeNotifier(api);
    final fcm = FcmService(
      apiClient: api,
      auth: auth,
      router: NotificationRouter(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      ),
      unreadBadgeNotifier: unreadBadge,
      enabled: false,
    );
    auth.attachSessionLifecycle(fcm);
    addTearDown(auth.dispose);
    addTearDown(unreadBadge.dispose);
    addTearDown(fcm.dispose);

    api.unreadCount = 5;
    await unreadBadge.refresh();
    expect(unreadBadge.count, 5);

    final pending = Completer<List<Conversation>>();
    api.pendingConversations = pending;
    final refresh = unreadBadge.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(api.archivedRequests.last, isFalse);

    auth.updateUser(User(id: 'account-b'));
    expect(unreadBadge.count, isNull);
    pending.complete([
      Conversation(
        id: 'old-account-conversation',
        otherUser: User(id: 'old-user', name: 'Pengguna lama'),
        unreadCount: 9,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ]);
    await refresh;

    expect(unreadBadge.count, isNull);
  });
}
