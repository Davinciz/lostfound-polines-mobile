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
import 'package:campus_lostfound_mobile/utils/app_theme.dart';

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

  Future<void> mount(
    WidgetTester tester, {
    ThemeMode themeMode = ThemeMode.light,
  }) async {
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
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const Scaffold(body: Text('Beranda test')),
        ),
      ),
    );
  }

  const claimTarget = NotificationTarget(
    NotificationDestination.claim,
    'claim-1',
  );
  const chatTarget = NotificationTarget(NotificationDestination.chat, 'chat-1');

  void showBanner(String title, {NotificationTarget target = claimTarget}) {
    router.showForeground(
      target: target,
      title: title,
      body: 'Isi banner',
      isCurrentSession: () => true,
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
    api.pending = Completer<Claim>();
    showBanner('Buka claim');
    await tester.pump();
    await tester.tap(find.text('Buka claim'));
    await tester.pump();
    expect(find.text('Buka claim'), findsNothing);
    expect(api.requestedClaim, 'claim-1');
    expect(find.byType(ClaimDetailScreen), findsNothing);

    api.pending!.complete(
      Claim(id: 'claim-1', status: ClaimStatus.pending, reason: 'Test'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ClaimDetailScreen), findsOneWidget);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('${mode.name} banner uses theme and category styles', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);
      await mount(tester, themeMode: mode);

      final material = find.descendant(
        of: find.byType(Dismissible),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material && widget.shape is RoundedRectangleBorder,
        ),
      );
      Color? iconTint(IconData icon) {
        final tile = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container && widget.decoration is BoxDecoration,
          ),
        );
        expect(tester.getSize(tile), const Size(40, 40));
        return (tester.widget<Container>(tile).decoration as BoxDecoration)
            .color;
      }

      showBanner('Pesan baru', target: chatTarget);
      await tester.pump();
      final chatTint = iconTint(Icons.chat_bubble_outline_rounded);
      final banner = tester.widget<Material>(material);
      final shape = banner.shape! as RoundedRectangleBorder;
      final dark = mode == ThemeMode.dark;
      expect(banner.color, Color(dark ? 0xFF1A1A1E : 0xFFFFFFFF));
      expect(shape.side.color, Color(dark ? 0xFF34343B : 0xFFE2E8F0));
      expect(shape.side.width, 1);
      expect(shape.borderRadius, BorderRadius.circular(14));
      final rect = tester.getRect(material);
      expect(rect.top, 32);
      expect(rect.left, 16);
      expect(tester.getSize(find.byType(Overlay).first).width - rect.right, 16);
      final title = tester.widget<Text>(find.text('Pesan baru'));
      final body = tester.widget<Text>(find.text('Isi banner'));
      expect(title.style!.fontSize, 14);
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(body.style!.fontSize, 13);
      expect(body.maxLines, 2);

      showBanner('Klaim baru');
      await tester.pump();
      expect(iconTint(Icons.assignment_turned_in_outlined), isNot(chatTint));
      router.dismissBanner();
      await tester.pump();
    });
  }

  testWidgets('close button has a 48 dp target and does not open a claim', (
    tester,
  ) async {
    await mount(tester);
    showBanner('Tutup klaim');
    await tester.pump();
    final close = find.byTooltip('Tutup notifikasi');
    expect(tester.getSize(close).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('Tutup klaim'), findsNothing);
    expect(api.requestedClaim, isNull);
  });

  testWidgets('swipe up dismisses without opening a claim', (tester) async {
    await mount(tester);
    showBanner('Geser klaim');
    await tester.pump();
    await tester.fling(find.text('Geser klaim'), const Offset(0, -100), 800);
    await tester.pumpAndSettle();
    expect(find.text('Geser klaim'), findsNothing);
    expect(api.requestedClaim, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping chat banner opens the requested conversation', (
    tester,
  ) async {
    api.conversations = [
      Conversation(
        id: 'chat-1',
        otherUser: User(id: 'them'),
        unreadCount: 0,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ];
    await mount(tester);
    showBanner('Buka chat', target: chatTarget);
    await tester.pump();
    await tester.tap(find.text('Buka chat'));
    await tester.pumpAndSettle();
    expect(find.text('Buka chat'), findsNothing);
    expect(
      tester.widget<ChatScreen>(find.byType(ChatScreen)).conversationId,
      'chat-1',
    );
    key.currentState!.pop();
    await tester.pumpAndSettle();
  });

  testWidgets('old banner callbacks and timer leave replacement intact', (
    tester,
  ) async {
    await mount(tester);
    showBanner('Banner lama');
    await tester.pump();
    final oldSwipe = tester
        .widget<Dismissible>(find.byType(Dismissible))
        .onDismissed!;
    final oldClose = tester
        .widget<IconButton>(find.byType(IconButton))
        .onPressed!;
    await tester.pump(const Duration(seconds: 3));

    showBanner('Banner sebelum frame');
    showBanner('Banner baru');
    oldSwipe(DismissDirection.up);
    oldClose();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Banner lama'), findsNothing);
    expect(find.text('Banner sebelum frame'), findsNothing);
    expect(find.text('Banner baru'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(Dismissible), findsNothing);
    router.dismissBanner();
    expect(tester.takeException(), isNull);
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
