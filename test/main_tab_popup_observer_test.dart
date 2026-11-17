import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';

class _ActionApiClient extends ApiClient {
  final List<Conversation> activeConversations = [_conversation('active')];
  final List<Conversation> archivedConversations = [
    _conversation('archived', archived: true),
  ];
  final List<bool> listRequests = [];
  int badgeGets = 0;
  Future<void>? archiveRequest;
  Future<void>? unarchiveRequest;
  Future<void>? deleteRequest;
  Object? archiveFailure;
  Object? unarchiveFailure;
  Object? deleteFailure;

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    listRequests.add(archived);
    return List.of(archived ? archivedConversations : activeConversations);
  }

  @override
  Future<void> archiveConversation(String id) async {
    await archiveRequest;
    if (archiveFailure != null) throw archiveFailure!;
    final item = activeConversations.removeAt(
      activeConversations.indexWhere((conversation) => conversation.id == id),
    );
    archivedConversations.add(
      _conversation(item.id, archived: true, unreadCount: item.unreadCount),
    );
  }

  @override
  Future<void> unarchiveConversation(String id) async {
    await unarchiveRequest;
    if (unarchiveFailure != null) throw unarchiveFailure!;
    final item = archivedConversations.removeAt(
      archivedConversations.indexWhere((conversation) => conversation.id == id),
    );
    activeConversations.add(
      _conversation(item.id, unreadCount: item.unreadCount),
    );
  }

  @override
  Future<void> deleteConversation(String id) async {
    await deleteRequest;
    if (deleteFailure != null) throw deleteFailure!;
    activeConversations.removeWhere((conversation) => conversation.id == id);
    archivedConversations.removeWhere(
      (conversation) => conversation.id == id,
    );
  }
}

Conversation _conversation(
  String id, {
  bool archived = false,
  int unreadCount = 3,
}) => Conversation(
  id: id,
  otherUser: User(id: 'user-$id', name: 'Chat $id'),
  unreadCount: unreadCount,
  isArchived: archived,
  createdAt: DateTime.utc(2026, 10, 18),
  updatedAt: DateTime.utc(2026, 10, 18),
);

DioException _deleteFailure(int statusCode) => DioException(
  requestOptions: RequestOptions(path: '/conversations'),
  response: Response(
    requestOptions: RequestOptions(path: '/conversations'),
    statusCode: statusCode,
  ),
);

class _PopupFixture {
  _PopupFixture(this.tester)
    : api = _ActionApiClient();

  final WidgetTester tester;
  final _ActionApiClient api;
  late final AuthProvider auth = AuthProvider(api);
  late final UnreadBadgeNotifier badge = UnreadBadgeNotifier(
    loadConversations: () async {
      api.badgeGets++;
      return api.getConversations();
    },
    isSessionActive: () => true,
  )..startSession();
  late final FcmService fcm = FcmService(
    apiClient: api,
    auth: auth,
    router: NotificationRouter(
      navigatorKey: GlobalKey<NavigatorState>(),
      apiClient: api,
      auth: auth,
    ),
    unreadBadgeNotifier: badge,
    enabled: false,
  );
  late final ChatService chatService = ChatService(api);

  Future<void> pump({bool pageButton = false}) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      badge.dispose();
      auth.dispose();
      fcm.dispose();
      chatService.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: badge),
          Provider<ChatService>.value(value: chatService),
          Provider<FcmService>.value(value: fcm),
        ],
        child: MaterialApp(
          navigatorObservers: [notificationRouteObserver, mainTabRouteObserver],
          home: Builder(
            builder: (context) => Stack(
              children: [
                const MainTabScreen(initialIndex: 2),
                if (pageButton)
                  Align(
                    alignment: Alignment.topRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Center(
                              child: TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Kembali'),
                              ),
                            ),
                          ),
                        ),
                      ),
                      child: const Text('Buka halaman uji'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await _pumpFrames(tester);
  }

  int get getsBeforeAction => api.badgeGets;

  Future<void> openActions(String name) async {
    await tester.longPress(find.text(name));
    await _pumpFrames(tester);
  }

  Future<void> showArchivedTab() async {
    await tester.tap(
      find.descendant(
        of: find.byType(ConversationListScreen),
        matching: find.text('Arsip'),
      ),
    );
    await _pumpFrames(tester);
  }
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('gagal mengarsipkan tidak refresh badge setelah sheet ditutup', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester)
      ..api.archiveFailure = StateError('archive failed');
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat active');
    await tester.tap(find.text('Arsipkan'));
    await _pumpFrames(tester);

    expect(fixture.api.badgeGets - badgeGetsBefore, 0);
    expect(find.text('Chat active'), findsOneWidget);
    expect(fixture.api.archivedConversations, hasLength(1));
  });

  testWidgets('gagal membuka arsip tidak refresh badge setelah sheet ditutup', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester)
      ..api.unarchiveFailure = StateError('unarchive failed');
    await fixture.pump();
    await fixture.showArchivedTab();
    expect(find.text('Chat archived'), findsOneWidget);
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat archived');
    await tester.tap(find.text('Buka arsip'));
    await _pumpFrames(tester);

    expect(fixture.api.badgeGets - badgeGetsBefore, 0);
    expect(find.text('Chat archived'), findsOneWidget);
    expect(fixture.api.activeConversations, hasLength(1));
    expect(fixture.api.activeConversations.single.id, 'active');
  });

  testWidgets('gagal menghapus dari menu tidak refresh badge', (tester) async {
    final fixture = _PopupFixture(tester)
      ..api.deleteFailure = _deleteFailure(500);
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat active');
    await tester.tap(find.text('Hapus'));
    await _pumpFrames(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await _pumpFrames(tester);

    expect(fixture.api.badgeGets - badgeGetsBefore, 0);
    expect(find.text('Chat active'), findsOneWidget);
  });

  testWidgets('swipe delete 409 mempertahankan item tanpa refresh badge', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester)
      ..api.deleteFailure = _deleteFailure(409);
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await tester.fling(
      find.byKey(const ValueKey('conversation-active')),
      const Offset(-1000, 0),
      1000,
    );
    await _pumpFrames(tester);
    expect(find.text('Hapus chat?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Mengerti'));
    await _pumpFrames(tester);

    expect(fixture.api.badgeGets - badgeGetsBefore, 0);
    expect(find.text('Chat active'), findsOneWidget);
  });

  testWidgets('arsip sukses hanya refresh badge setelah API selesai', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester);
    final request = Completer<void>();
    fixture.api.archiveRequest = request.future;
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat active');
    await tester.tap(find.text('Arsipkan'));
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 0);

    request.complete();
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 1);
  });

  testWidgets('buka arsip sukses hanya refresh badge setelah API selesai', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester);
    final request = Completer<void>();
    fixture.api.unarchiveRequest = request.future;
    await fixture.pump();
    await fixture.showArchivedTab();
    expect(find.text('Chat archived'), findsOneWidget);
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat archived');
    await tester.tap(find.text('Buka arsip'));
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 0);

    request.complete();
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 1);
  });

  testWidgets('hapus menu sukses hanya refresh badge setelah API selesai', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester);
    final request = Completer<void>();
    fixture.api.deleteRequest = request.future;
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await fixture.openActions('Chat active');
    await tester.tap(find.text('Hapus'));
    await _pumpFrames(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 0);

    request.complete();
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 1);
  });

  testWidgets('swipe delete sukses hanya refresh badge setelah API selesai', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester);
    final request = Completer<void>();
    fixture.api.deleteRequest = request.future;
    await fixture.pump();
    final badgeGetsBefore = fixture.getsBeforeAction;

    await tester.fling(
      find.byKey(const ValueKey('conversation-active')),
      const Offset(-1000, 0),
      1000,
    );
    await _pumpFrames(tester);
    expect(find.text('Hapus chat?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 0);

    request.complete();
    await _pumpFrames(tester);
    expect(fixture.api.badgeGets - badgeGetsBefore, 1);
  });

  testWidgets('pop PageRoute tetap refresh badge lewat observer aplikasi', (
    tester,
  ) async {
    final fixture = _PopupFixture(tester);
    await fixture.pump(pageButton: true);
    final badgeGetsBefore = fixture.getsBeforeAction;

    await tester.tap(find.text('Buka halaman uji'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Kembali'));
    await _pumpFrames(tester);

    expect(fixture.api.badgeGets - badgeGetsBefore, 1);
  });
}
