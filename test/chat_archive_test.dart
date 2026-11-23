import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';

Map<String, dynamic> _conversationJson(
  String id,
  String name, {
  bool archived = false,
}) {
  return {
    'id': id,
    'claim_id': null,
    'other_user': {'id': 'user-$id', 'name': name},
    'unread_count': 0,
    'is_archived': archived,
    'created_at': '2026-10-18T08:00:00Z',
    'updated_at': '2026-10-18T08:00:00Z',
  };
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({this.failDeleteWith});

  /// Status code yang dikembalikan `deleteConversation`, null = sukses.
  final int? failDeleteWith;

  final List<bool> listCalls = [];
  final List<String> deleted = [];
  final List<String> archived = [];
  final List<String> unarchived = [];

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    listCalls.add(archived);
    if (archived) {
      return [
        Conversation.fromJson(
          _conversationJson('conv-arch', 'Chat Arsip', archived: true),
        ),
      ];
    }
    return [
      Conversation.fromJson(_conversationJson('conv-normal', 'Chat Normal')),
    ];
  }

  @override
  Future<void> archiveConversation(String id) async => archived.add(id);

  @override
  Future<void> unarchiveConversation(String id) async => unarchived.add(id);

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
  }
}

Future<void> _pump(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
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
}

void main() {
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
    await _pump(tester, api);

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    // Tap tombol "Hapus" di dalam dialog (bukan menu sheet).
    await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(api.deleted, ['conv-normal']);
    expect(find.text('Chat Normal'), findsNothing);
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
    await _pump(tester, api);
    api.listCalls.clear();

    await tester.longPress(find.text('Chat Normal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arsipkan'));
    await tester.pumpAndSettle();

    expect(api.archived, ['conv-normal']);
    expect(api.listCalls, containsAll([false, true]));
  });
}