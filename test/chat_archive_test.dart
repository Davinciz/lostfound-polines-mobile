import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';

Map<String, dynamic> _conversationJson(
  String id,
  String name, {
  bool archived = false,
  int unreadCount = 0,
}) {
  return {
    'id': id,
    'claim_id': null,
    'other_user': {'id': 'user-$id', 'name': name},
    'unread_count': unreadCount,
    'is_archived': archived,
    'created_at': '2026-10-18T08:00:00Z',
    'updated_at': '2026-10-18T08:00:00Z',
  };
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({
    this.failDeleteWith,
    this.failArchive = false,
    this.failUnarchive = false,
  }) : activeConversations = [
         Conversation.fromJson(
           _conversationJson('conv-normal', 'Chat Normal', unreadCount: 3),
         ),
       ],
       archivedConversations = [
         Conversation.fromJson(
           _conversationJson(
             'conv-arch',
             'Chat Arsip',
             archived: true,
             unreadCount: 5,
           ),
         ),
       ];

  /// Status code yang dikembalikan `deleteConversation`, null = sukses.
  final int? failDeleteWith;
  final bool failArchive;
  final bool failUnarchive;

  final List<bool> listCalls = [];
  final List<String> deleted = [];
  final List<String> archived = [];
  final List<String> unarchived = [];
  final List<Conversation> activeConversations;
  final List<Conversation> archivedConversations;
  int badgeLoads = 0;

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    listCalls.add(archived);
    return List.of(archived ? archivedConversations : activeConversations);
  }

  @override
  Future<void> archiveConversation(String id) async {
    if (failArchive) throw StateError('archive failed');
    archived.add(id);
    final conversation = activeConversations.removeWhereById(id);
    archivedConversations.add(
      Conversation.fromJson(
        _conversationJson(
          conversation.id,
          conversation.otherUser.name!,
          archived: true,
          unreadCount: conversation.unreadCount,
        ),
      ),
    );
  }

  @override
  Future<void> unarchiveConversation(String id) async {
    if (failUnarchive) throw StateError('unarchive failed');
    unarchived.add(id);
    final conversation = archivedConversations.removeWhereById(id);
    activeConversations.add(
      Conversation.fromJson(
        _conversationJson(
          conversation.id,
          conversation.otherUser.name!,
          unreadCount: conversation.unreadCount,
        ),
      ),
    );
  }

  @override
  Future<void> deleteConversation(String id) async {
    if (failDeleteWith != null) {
      throw DioException(
        requestOptions: RequestOptions(path: '/conversations/$id'),
        response: Response(
          requestOptions: RequestOptions(path: '/conversations/$id'),
          statusCode: failDeleteWith,
          data: {'message': 'Chat terkait claim aktif'},
        ),
      );
    }
    deleted.add(id);
    activeConversations.removeWhere((conversation) => conversation.id == id);
    archivedConversations.removeWhere((conversation) => conversation.id == id);
  }
}

extension on List<Conversation> {
  Conversation removeWhereById(String id) =>
      removeAt(indexWhere((conversation) => conversation.id == id));
}

Future<UnreadBadgeNotifier> _pump(WidgetTester tester, _FakeApiClient api) async {
  final unreadBadge = UnreadBadgeNotifier(
    loadConversations: () {
      api.badgeLoads++;
      return api.getConversations(archived: false);
    },
    isSessionActive: () => true,
  )..startSession();
  addTearDown(unreadBadge.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unreadBadge),
        Provider<ChatService>(
          create: (_) => ChatService(api),
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ConversationListScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await unreadBadge.refresh();
  await tester.pump();
  return unreadBadge;
}

void main() {
  testWidgets(
    'photo-only preview has a camera icon and keeps the unread badge',
    (tester) async {
      final api = _FakeApiClient();
      api.activeConversations
        ..clear()
        ..addAll([
          Conversation.fromJson({
            ..._conversationJson('photo', 'Foto saja', unreadCount: 3),
            'last_message': {
              'id': 'photo-id',
              'message': null,
              'has_image': true,
            },
          }),
          Conversation.fromJson({
            ..._conversationJson('caption', 'Foto dan caption'),
            'last_message': {
              'id': 'caption-id',
              'message': 'Bukti kepemilikan',
              'has_image': true,
            },
          }),
        ]);
      await _pump(tester, api);

      expect(find.text('Foto'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
      expect(find.text('Bukti kepemilikan'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    },
  );

  testWidgets('tab Arsip memakai daftar terarsip', (tester) async {
    final api = _FakeApiClient();
    await _pump(tester, api);

    // Daftar normal tampil di tab pertama.
    expect(find.text('Chat Normal'), findsOneWidget);
    expect(find.text('Chat Arsip'), findsNothing);
    expect(api.listCalls, containsAll([false, true]));

    await tester.tap(find.text('Arsip'));
    await tester.pumpAndSettle();

    expect(find.text('Chat Arsip'), findsOneWidget);
    expect(find.text('Diarsipkan'), findsOneWidget);
  });

  testWidgets('Batal pada dialog hapus tidak memanggil DELETE', (tester) async {
    final api = _FakeApiClient();
    await _pump(tester, api);

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Hapus chat?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(api.deleted, isEmpty);
    expect(find.text('Chat Normal'), findsOneWidget);
  });

  testWidgets('konfirmasi hapus memanggil DELETE dan menghapus item', (
    tester,
  ) async {
    final api = _FakeApiClient();
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeDelete = api.badgeLoads;

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    // Tap tombol "Hapus" di dalam dialog (bukan menu sheet).
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(api.deleted, ['conv-normal']);
    expect(find.text('Chat Normal'), findsNothing);
    expect(api.badgeLoads, badgeLoadsBeforeDelete + 1);
    expect(badge.count, 0);
  });

  testWidgets('swipe delete refreshes badge and shows empty state', (
    tester,
  ) async {
    final api = _FakeApiClient();
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeDelete = api.badgeLoads;

    await tester.drag(find.text('Chat Normal'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus chat?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(api.deleted, ['conv-normal']);
    expect(api.badgeLoads, badgeLoadsBeforeDelete + 1);
    expect(badge.count, 0);
    expect(find.text('Belum ada percakapan'), findsOneWidget);
  });

  testWidgets('gagal menghapus chat tidak refresh badge', (tester) async {
    final api = _FakeApiClient(failDeleteWith: 409);
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeDelete = api.badgeLoads;

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();

    expect(api.badgeLoads, badgeLoadsBeforeDelete);
    expect(badge.count, 3);
    expect(find.text('Chat Normal'), findsOneWidget);
  });

  testWidgets('409 menampilkan peringatan dan mempertahankan chat', (
    tester,
  ) async {
    final api = _FakeApiClient(failDeleteWith: 409);
    await _pump(tester, api);

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Chat belum bisa dihapus'), findsOneWidget);
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();

    expect(api.deleted, isEmpty);
    expect(find.text('Chat Normal'), findsOneWidget);
    expect(find.text('Chat dihapus dari daftar kamu'), findsNothing);
  });

  testWidgets('Arsipkan memanggil endpoint arsip lalu memuat ulang daftar', (
    tester,
  ) async {
    final api = _FakeApiClient();
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeArchive = api.badgeLoads;
    api.listCalls.clear();

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arsipkan'));
    await tester.pumpAndSettle();

    expect(api.archived, ['conv-normal']);
    expect(api.listCalls, containsAll([false, true]));
    expect(api.badgeLoads, badgeLoadsBeforeArchive + 1);
    expect(badge.count, 0);
  });

  testWidgets('gagal mengarsipkan chat tidak refresh badge', (tester) async {
    final api = _FakeApiClient(failArchive: true);
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeArchive = api.badgeLoads;

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arsipkan'));
    await tester.pumpAndSettle();

    expect(api.badgeLoads, badgeLoadsBeforeArchive);
    expect(badge.count, 3);
    expect(find.text('Chat Normal'), findsOneWidget);
  });

  testWidgets('buka arsip sukses refresh badge setelah request berhasil', (
    tester,
  ) async {
    final api = _FakeApiClient();
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeUnarchive = api.badgeLoads;

    await tester.tap(find.text('Arsip'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Chat Arsip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka arsip'));
    await tester.pumpAndSettle();

    expect(api.unarchived, ['conv-arch']);
    expect(api.badgeLoads, badgeLoadsBeforeUnarchive + 1);
    expect(badge.count, 8);
    expect(find.text('Chat Arsip'), findsNothing);
  });

  testWidgets('gagal membuka arsip tidak refresh badge', (tester) async {
    final api = _FakeApiClient(failUnarchive: true);
    final badge = await _pump(tester, api);
    final badgeLoadsBeforeUnarchive = api.badgeLoads;

    await tester.tap(find.text('Arsip'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Chat Arsip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka arsip'));
    await tester.pumpAndSettle();

    expect(api.badgeLoads, badgeLoadsBeforeUnarchive);
    expect(badge.count, 3);
    expect(find.text('Chat Arsip'), findsOneWidget);
  });
}
