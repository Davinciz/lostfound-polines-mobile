import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/main.dart' as app;
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Claim _claimForPopTest() => Claim.fromJson({
  'id': 'claim',
  'claimant_id': 'claimant',
  'status': 'accepted',
  'reason': 'Alasan',
  'found_report': {
    'id': 'found-report',
    'reporter_id': 'receiver',
    'title': 'Barang',
    'status': 'pending',
  },
});

class _BadgeApiClient extends ApiClient {
  int unreadCount = 0;
  bool failConversations = false;
  bool failReports = false;
  Completer<List<Conversation>>? pendingConversations;
  final List<bool> archivedRequests = [];
  int claimGets = 0;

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
  Future<Claim> getClaim(String id) async {
    claimGets++;
    final claim = _claimForPopTest();
    return Claim(
      id: id,
      claimantId: claim.claimantId,
      status: claim.status,
      reason: claim.reason,
      foundReport: claim.foundReport,
    );
  }

  @override
  Future<Conversation> createConversation({
    String? claimId,
    String? otherUserId,
    String? lostReportId,
    String? foundReportId,
    String? currentUserId,
  }) async => Conversation(
    id: 'conversation',
    claimId: claimId,
    otherUser: User(id: 'claimant', name: 'Pengguna'),
    unreadCount: 0,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async => [];

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    if (failReports) throw StateError('offline');
    return PaginatedResponse(
      data: const [],
      currentPage: 1,
      lastPage: 1,
      total: 0,
    );
  }

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    if (failReports) throw StateError('offline');
    return PaginatedResponse(
      data: const [],
      currentPage: 1,
      lastPage: 1,
      total: 0,
    );
  }

  @override
  Future<void> logout() async {}
}

class _AuthenticatedAuth extends AuthProvider {
  _AuthenticatedAuth(super.apiClient);

  @override
  bool get isAuthenticated => true;
}

class _PendingCleanupFcmService extends FcmService {
  _PendingCleanupFcmService({
    required super.apiClient,
    required super.auth,
    required super.router,
    required super.unreadBadgeNotifier,
    required this.cleanupStarted,
    required this.releaseCleanup,
  }) : super(enabled: false);

  final Completer<void> cleanupStarted;
  final Completer<void> releaseCleanup;

  @override
  Future<void> endSession() async {
    final cleanup = super.endSession();
    cleanupStarted.complete();
    await cleanup;
    await releaseCleanup.future;
  }
}

void main() {
  testWidgets('main badge wiring reads active conversations and renders counts', (
    tester,
  ) async {
    final api = _BadgeApiClient();
    api.failReports = true;
    final auth = _AuthenticatedAuth(api);
    final unreadBadge = app.createUnreadBadgeNotifier(api, auth);
    addTearDown(auth.dispose);
    addTearDown(unreadBadge.dispose);
    final contextKey = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unreadBadge),
        ],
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
    api.failReports = true;
    final auth = _AuthenticatedAuth(api);
    final unreadBadge = app.createUnreadBadgeNotifier(api, auth);
    unreadBadge.startSession();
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
    addTearDown(auth.dispose);
    addTearDown(unreadBadge.dispose);
    addTearDown(fcm.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unreadBadge),
          Provider<ChatService>(
            create: (_) => ChatService(api),
            dispose: (_, service) => service.dispose(),
          ),
          Provider<FcmService>.value(value: fcm),
        ],
        child: const MaterialApp(home: MainTabScreen(initialIndex: 0)),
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

  for (final disabled in [false, true]) {
    testWidgets('Tab entrance and mounted state, reduced=$disabled', (
      tester,
    ) async {
      final api = _BadgeApiClient();
      api.failReports = true;
      final auth = _AuthenticatedAuth(api)
        ..updateUser(User(id: 'me', name: 'Pengguna Polines'));
      final unreadBadge = app.createUnreadBadgeNotifier(api, auth);
      unreadBadge.startSession();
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
      addTearDown(auth.dispose);
      addTearDown(unreadBadge.dispose);
      addTearDown(fcm.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: api),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<UnreadBadgeNotifier>.value(
              value: unreadBadge,
            ),
            Provider<ChatService>(
              create: (_) => ChatService(api),
              dispose: (_, service) => service.dispose(),
            ),
            Provider<FcmService>.value(value: fcm),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: disabled),
              child: child!,
            ),
            home: const MainTabScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final home = tester.element(find.byType(HomeScreen));
      final search = tester.state<SearchScreenState>(
        find.byType(SearchScreen, skipOffstage: false),
      );
      final chat = tester.state<ConversationListScreenState>(
        find.byType(ConversationListScreen, skipOffstage: false),
      );
      final stack = find.byType(IndexedStack);
      final tabOpacity = find.ancestor(
        of: stack,
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(tabOpacity).opacity, 1);

      await tester.tap(find.byTooltip('Profil'));
      await tester.pump();
      expect(tester.widget<IndexedStack>(stack).index, 3);
      expect(tester.widget<Opacity>(tabOpacity).opacity, disabled ? 1 : 0);
      final header = find.ancestor(
        of: find.text('Edit Profil'),
        matching: find.byType(Opacity),
      );
      expect(
        tester.widgetList<Opacity>(header).map((w) => w.opacity),
        disabled ? everyElement(1) : everyElement(0),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(tabOpacity).opacity, 1);

      await tester.tap(find.byTooltip('Beranda'));
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(HomeScreen)), same(home));
      expect(
        tester.state(find.byType(SearchScreen, skipOffstage: false)),
        same(search),
      );
      expect(
        tester.state(find.byType(ConversationListScreen, skipOffstage: false)),
        same(chat),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('resume and pop refreshes stay gated during and after manual logout', (
    tester,
  ) async {
    final api = _BadgeApiClient()
      ..unreadCount = 7
      ..failReports = true;
    final auth = _AuthenticatedAuth(api);
    final unreadBadge = app.createUnreadBadgeNotifier(api, auth);
    final cleanupStarted = Completer<void>();
    final releaseCleanup = Completer<void>();
    final fcm = _PendingCleanupFcmService(
      apiClient: api,
      auth: auth,
      router: NotificationRouter(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      ),
      unreadBadgeNotifier: unreadBadge,
      cleanupStarted: cleanupStarted,
      releaseCleanup: releaseCleanup,
    );
    auth.attachSessionLifecycle(fcm);
    addTearDown(auth.dispose);
    addTearDown(unreadBadge.dispose);
    addTearDown(fcm.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unreadBadge),
          Provider<ChatService>(
            create: (_) => ChatService(api),
            dispose: (_, service) => service.dispose(),
          ),
          Provider<FcmService>.value(value: fcm),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Stack(
                children: [
                  const MainTabScreen(initialIndex: 0),
                  Align(
                    alignment: Alignment.topRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ClaimDetailScreen(claim: _claimForPopTest()),
                        ),
                      ),
                      child: const Text('Buka detail uji'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await unreadBadge.refresh();
    expect(unreadBadge.count, 7);
    final activeRequestsBeforeLogout = api.archivedRequests
        .where((archived) => !archived)
        .length;
    expect(activeRequestsBeforeLogout, greaterThan(0));

    await tester.tap(find.text('Buka detail uji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka Chat'));
    await tester.pumpAndSettle();

    final logout = auth.logout();
    await cleanupStarted.future;
    expect(auth.isLoggingOut, isTrue);
    expect(unreadBadge.count, isNull);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      api.archivedRequests.where((archived) => !archived),
      hasLength(activeRequestsBeforeLogout),
    );
    expect(unreadBadge.count, isNull);

    releaseCleanup.complete();
    await logout;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await unreadBadge.refresh();

    expect(
      api.archivedRequests.where((archived) => !archived),
      hasLength(activeRequestsBeforeLogout),
    );
    expect(unreadBadge.count, isNull);
    expect(api.claimGets, greaterThan(1));
  });

  test('real badge wiring hides account A count when account B fetch fails', () async {
    final api = _BadgeApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'account-a'));
    final unreadBadge = app.createUnreadBadgeNotifier(api, auth)
      ..startSession();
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
    unreadBadge.startSession();
    expect(unreadBadge.count, isNull);
    await unreadBadge.refresh();

    expect(unreadBadge.count, isNull);
  });

  test('real badge wiring ignores a pending account A request after account switch', () async {
    final api = _BadgeApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'account-a'));
    final unreadBadge = app.createUnreadBadgeNotifier(api, auth)
      ..startSession();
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
    unreadBadge.startSession();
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
