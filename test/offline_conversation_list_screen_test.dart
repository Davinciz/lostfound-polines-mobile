import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/widgets/network_error_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  final Map<bool, List<Object?>> outcomes;
  final Map<bool, int> calls = {false: 0, true: 0};

  _Api(this.outcomes, {String? name = 'Nadia'})
    : _conversation = Conversation.fromJson({
        'id': 'conversation-1',
        'claim_id': null,
        'other_user': {'id': 'user-1', 'name': name},
        'unread_count': 0,
        'is_archived': false,
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      });

  final Conversation _conversation;

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    final call = calls[archived]!;
    calls[archived] = call + 1;
    final values = outcomes[archived] ?? const [];
    final outcome = call < values.length ? values[call] : null;
    if (outcome != null) throw outcome;
    return archived ? [] : [_conversation];
  }
}

DioException _networkError() => DioException(
  requestOptions: RequestOptions(path: '/conversations'),
  type: DioExceptionType.connectionError,
);

DioException _serverError() => DioException(
  requestOptions: RequestOptions(path: '/conversations'),
  response: Response(
    requestOptions: RequestOptions(path: '/conversations'),
    statusCode: 500,
    data: {'message': 'Internal Server Error'},
  ),
  type: DioExceptionType.badResponse,
);

Widget _app(_Api api) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    Provider<ChatService>(
      create: (_) => ChatService(api),
      dispose: (_, service) => service.dispose(),
    ),
  ],
  child: const MaterialApp(home: ConversationListScreen()),
);

void main() {
  for (final (name, initials) in const <(String?, String)>[
    ('Dorama Aster Galaksi', 'DA'),
    ('Tsaqif Satria', 'TS'),
    ('Dorama [0.00.00.0.00]', 'D'),
    ('Dorama [IK-2B] Aster', 'DA'),
    ('Dorama (IK-2B) Aster', 'DA'),
    ('[0.00.00.0.00]', '?'),
    ('', '?'),
    (null, '?'),
  ]) {
    testWidgets('conversation avatar renders $initials for "$name"', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_Api({}, name: name)));
      await tester.pumpAndSettle();

      final tile = tester.widget<ListTile>(find.byType(ListTile));
      final avatar = tile.leading! as CircleAvatar;
      expect((avatar.child! as Text).data, initials);
      final title = tile.title! as Row;
      final nameLabel = title.children.first as Flexible;
      expect((nameLabel.child as Text).data, name ?? 'Unknown');
    });
  }

  testWidgets('error koneksi menampilkan state offline', (tester) async {
    final api = _Api({
      false: [_networkError()],
      true: [_networkError()],
    });
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsOneWidget);
  });

  testWidgets('error server menampilkan pesan server', (tester) async {
    final api = _Api({
      false: [_serverError()],
      true: [_serverError()],
    });
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsNothing);
    expect(find.text('Server bermasalah'), findsOneWidget);
  });

  testWidgets('coba lagi memuat ulang dan menampilkan percakapan', (
    tester,
  ) async {
    final api = _Api({
      false: [_networkError()],
      true: [_networkError()],
    });
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(api.calls[false], 2);
    expect(api.calls[true], 2);
    expect(find.text('Nadia'), findsOneWidget);
    expect(find.byType(NetworkErrorState), findsNothing);
  });
}
