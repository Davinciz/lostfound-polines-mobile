import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _ReadOnlyApiClient extends ApiClient {
  _ReadOnlyApiClient({this.sendFailureReason, this.claimStatus});

  final String? sendFailureReason;
  final String? claimStatus;
  int sendCalls = 0;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async => [];

  @override
  Future<Claim> getClaim(String id) async => Claim.fromJson({
    'id': id,
    'claimant_id': 'other',
    'status': claimStatus ?? 'pending',
    'reason': 'alasan pengajuan',
    'found_report': {
      'id': 'report-one',
      'reporter_id': 'me',
      'title': 'Barang',
    },
  });

  @override
  Future<ChatMessage> sendMessage(String conversationId, String message) async {
    sendCalls++;
    final request = RequestOptions(
      path: '/conversations/$conversationId/messages',
    );
    throw DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: 422,
        data: {
          'message': 'Chat tidak dapat menerima pesan.',
          if (sendFailureReason != null) 'reason': sendFailureReason,
        },
      ),
    );
  }
}

Future<void> _pumpChat(
  WidgetTester tester,
  _ReadOnlyApiClient api, {
  bool canSend = true,
  String? readonlyReason,
  String? claimId,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>(
          create: (_) => ChatService(api),
          dispose: (_, service) => service.dispose(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api)..updateUser(User(id: 'me')),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatScreen(
          conversationId: 'conversation-one',
          claimId: claimId,
          otherUser: User(id: 'other', name: 'Pelapor'),
          canSend: canSend,
          readonlyReason: readonlyReason,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('chat normal tetap menampilkan kolom input', (tester) async {
    final api = _ReadOnlyApiClient();
    await _pumpChat(tester, api);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.send), findsOneWidget);
    expect(
      find.text(
        'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
      ),
      findsNothing,
    );
  });

  testWidgets('claim_closed menyembunyikan input dan menampilkan banner', (
    tester,
  ) async {
    final api = _ReadOnlyApiClient();
    await _pumpChat(
      tester,
      api,
      canSend: false,
      readonlyReason: 'claim_closed',
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.send), findsNothing);
    expect(
      find.text(
        'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('user_blocked menampilkan penjelasan pembatasan akun', (
    tester,
  ) async {
    final api = _ReadOnlyApiClient();
    await _pumpChat(
      tester,
      api,
      canSend: false,
      readonlyReason: 'user_blocked',
    );

    expect(find.byType(TextField), findsNothing);
    expect(
      find.text('Akunmu sedang dibatasi sehingga tidak bisa mengirim pesan.'),
      findsOneWidget,
    );
  });

  for (final status in ['rejected', 'withdrawn']) {
    testWidgets('claim $status yang dimuat menutup kolom input', (
      tester,
    ) async {
      final api = _ReadOnlyApiClient(claimStatus: status);
      await _pumpChat(tester, api, claimId: 'claim-one');

      expect(find.byType(TextField), findsNothing);
      expect(
        find.text(
          'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('claim returned tetap mengizinkan pengiriman', (tester) async {
    final api = _ReadOnlyApiClient(claimStatus: 'returned');
    await _pumpChat(tester, api, claimId: 'claim-one');

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.send), findsOneWidget);
  });

  testWidgets('HTTP 422 dengan reason mengubah layar menjadi read-only', (
    tester,
  ) async {
    final api = _ReadOnlyApiClient(sendFailureReason: 'claim_closed');
    await _pumpChat(tester, api);

    await tester.enterText(find.byType(TextField), 'Halo');
    await tester.pump();
    final sendButton = find.ancestor(
      of: find.byIcon(Icons.send),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(sendButton).onPressed, isNotNull);
    await tester.tap(sendButton);
    await tester.pumpAndSettle();

    expect(api.sendCalls, 1);
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.send), findsNothing);
    expect(
      find.text(
        'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Gagal mengirim pesan'), findsNothing);
  });
}
