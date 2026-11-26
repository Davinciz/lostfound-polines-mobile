import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';

void main() {
  late _Api api;
  late AuthProvider auth;
  late GlobalKey<NavigatorState> key;
  late NotificationRouter router;

  setUp(() {
    api = _Api();
    auth = AuthProvider(api)..updateUser(User(id: 'me'));
    key = GlobalKey<NavigatorState>();
    router = NotificationRouter(navigatorKey: key, apiClient: api, auth: auth);
  });
  tearDown(() {
    router.dismissBanner();
    auth.dispose();
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<ChatService>(
            create: (_) => _Chat(api),
            dispose: (_, chat) => chat.dispose(),
          ),
        ],
        child: MaterialApp(
          navigatorKey: key,
          navigatorObservers: [notificationRouteObserver],
          home: const Scaffold(body: Text('Beranda test')),
        ),
      ),
    );
  }

  testWidgets('claim is fetched and passed to ClaimDetailScreen', (
    tester,
  ) async {
    await mount(tester);
    await router.open(
      const NotificationTarget(NotificationDestination.claim, 'claim-1'),
      isCurrentSession: () => true,
    );
    await tester.pumpAndSettle();
    expect(api.requestedClaim, 'claim-1');
    expect(
      tester.widget<ClaimDetailScreen>(find.byType(ClaimDetailScreen)).claim.id,
      'claim-1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'chat resolves otherUser and reportContext and tracks visible routes',
    (tester) async {
      final report = ConversationReport(
        id: 'report-1',
        isLost: true,
        title: 'Barang test',
      );
      api.conversations = [
        Conversation(
          id: 'chat-1',
          otherUser: User(id: 'them', name: 'Lawan bicara'),
          reportContext: report,
          unreadCount: 0,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ];
      await mount(tester);
      await router.open(
        const NotificationTarget(NotificationDestination.chat, 'chat-1'),
        isCurrentSession: () => true,
      );
      await tester.pumpAndSettle();
      final chat = tester.widget<ChatScreen>(find.byType(ChatScreen));
      expect(chat.otherUser.id, 'them');
      expect(chat.reportContext, same(report));
      expect(activeChatTracker.conversationId, 'chat-1');
      unawaited(
        key.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Detail test')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(activeChatTracker.conversationId, isNull);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(activeChatTracker.conversationId, 'chat-1');
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(activeChatTracker.conversationId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final status in [403, 404, null]) {
    testWidgets(
      'claim failure $status shows friendly snackbar without navigation',
      (tester) async {
        final request = RequestOptions(path: '/claims/missing');
        api.error = DioException(
          requestOptions: request,
          response: status == null
              ? null
              : Response(requestOptions: request, statusCode: status),
        );
        await mount(tester);
        await router.open(
          const NotificationTarget(NotificationDestination.claim, 'missing'),
          isCurrentSession: () => true,
        );
        await tester.pumpAndSettle();
        final expected = status == 403
            ? 'Kamu tidak memiliki izin untuk melakukan aksi ini.'
            : status == 404
            ? 'Notifikasi ini sudah tidak tersedia.'
            : 'Tidak bisa terhubung ke server. Periksa koneksi lalu coba lagi.';
        expect(find.text(expected), findsOneWidget);
        expect(find.byType(ClaimDetailScreen), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }

  testWidgets(
    'signed-out tap does not fetch; logout during fetch prevents navigation',
    (tester) async {
      await mount(tester);
      auth.forceLogout();
      await router.open(
        const NotificationTarget(NotificationDestination.claim, 'ignored'),
        isCurrentSession: () => true,
      );
      expect(api.requestedClaim, isNull);
      auth.updateUser(User(id: 'me'));
      api.pending = Completer<Claim>();
      final opening = router.open(
        const NotificationTarget(NotificationDestination.claim, 'delayed'),
        isCurrentSession: () => auth.isAuthenticated,
      );
      auth.forceLogout();
      api.pending!.complete(
        Claim(id: 'delayed', status: ClaimStatus.pending, reason: 'Test'),
      );
      await opening;
      await tester.pumpAndSettle();
      expect(find.byType(ClaimDetailScreen), findsNothing);
    },
  );

  testWidgets(
    'cancelled fetch from A cannot navigate over B or block B notification',
    (tester) async {
      await mount(tester);
      final pendingA = Completer<Claim>();
      api.pending = pendingA;
      final first = router.open(
        const NotificationTarget(NotificationDestination.claim, 'claim-A'),
        isCurrentSession: () => true,
      );
      router.cancelPending();
      auth.updateUser(User(id: 'B'));
      api.pending = null;
      await router.open(
        const NotificationTarget(NotificationDestination.claim, 'claim-B'),
        isCurrentSession: () => true,
      );
      await tester.pumpAndSettle();
      pendingA.complete(
        Claim(id: 'claim-A', status: ClaimStatus.pending, reason: 'Test'),
      );
      await first;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ClaimDetailScreen>(find.byType(ClaimDetailScreen))
            .claim
            .id,
        'claim-B',
      );
    },
  );

  testWidgets('banner shows title/body and disappears after four seconds', (
    tester,
  ) async {
    await mount(tester);
    router.showForeground(
      target: const NotificationTarget(
        NotificationDestination.claim,
        'claim-1',
      ),
      title: 'Judul banner',
      body: 'Isi banner',
      isCurrentSession: () => true,
    );
    await tester.pump();
    expect(find.text('Judul banner'), findsOneWidget);
    expect(find.text('Isi banner'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Judul banner'), findsNothing);
    expect(api.requestedClaim, isNull);
  });

  testWidgets('tapping banner opens target and removes banner', (tester) async {
    await mount(tester);
    router.showForeground(
      target: const NotificationTarget(
        NotificationDestination.claim,
        'claim-1',
      ),
      title: 'Buka claim',
      body: 'Isi banner',
      isCurrentSession: () => true,
    );
    await tester.pump();
    await tester.tap(find.text('Buka claim'));
    await tester.pumpAndSettle();
    expect(find.text('Buka claim'), findsNothing);
    expect(find.byType(ClaimDetailScreen), findsOneWidget);
  });
}

class _Api extends ApiClient {
  String? requestedClaim;
  Object? error;
  Completer<Claim>? pending;
  List<Conversation> conversations = [];

  @override
  Future<Claim> getClaim(String id) async {
    requestedClaim = id;
    if (error != null) throw error!;
    if (pending != null) return pending!.future;
    return Claim(id: id, status: ClaimStatus.pending, reason: 'Test');
  }

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async =>
      conversations;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async => [];
}

class _Chat extends ChatService {
  _Chat(super.apiClient);
  @override
  Future<void> subscribe(
    String conversationId, {
    required Object owner,
  }) async {}
  @override
  Future<void> unsubscribe(
    String conversationId, {
    required Object owner,
  }) async {}
}
