import 'dart:io';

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
  _ReadOnlyApiClient({
    this.sendFailureReason,
    this.claimStatus,
    this.statusAfterClaimAction,
    this.messages = const [],
  });

  final String? sendFailureReason;
  final String? claimStatus;
  final String? statusAfterClaimAction;
  final List<ChatMessage> messages;
  int sendCalls = 0;
  int markConversationReadCalls = 0;
  int claimGetCalls = 0;
  int rejectCalls = 0;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async => messages;

  @override
  Future<Claim> getClaim(String id) async {
    final status = claimGetCalls++ == 0
        ? claimStatus ?? 'pending'
        : statusAfterClaimAction ?? claimStatus ?? 'pending';
    return Claim.fromJson(_claimPayload(id, status));
  }

  @override
  Future<Claim> rejectClaim(String id, String reason) async {
    rejectCalls++;
    return Claim.fromJson(_claimPayload(id, 'rejected'));
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    markConversationReadCalls++;
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    String message, {
    File? image,
  }) async {
    sendCalls++;
    if (sendFailureReason == null) {
      final now = DateTime.now().toUtc().toIso8601String();
      return ChatMessage.fromJson({
        'id': 'server-message-$sendCalls',
        'conversation_id': conversationId,
        'sender_id': 'me',
        'message': message,
        'created_at': now,
        'updated_at': now,
      });
    }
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
          'reason': sendFailureReason,
        },
      ),
    );
  }

  Map<String, dynamic> _claimPayload(String id, String status) => {
    'id': id,
    'claimant_id': 'other',
    'status': status,
    'reason': 'alasan pengajuan',
    'closed_reason': status == 'rejected' ? 'Ciri barang berbeda' : null,
    'found_report': {
      'id': 'report-one',
      'reporter_id': 'me',
      'title': 'Barang',
    },
  };
}

ChatMessage _message(String text) => ChatMessage.fromJson({
  'id': 'incoming-message',
  'conversation_id': 'conversation-one',
  'sender_id': 'other',
  'message': text,
  'created_at': '2026-11-14T08:00:00Z',
  'updated_at': '2026-11-14T08:00:00Z',
});

Future<void> _pumpChat(
  WidgetTester tester,
  _ReadOnlyApiClient api, {
  bool canSend = true,
  String? readonlyReason,
  String? claimId,
  String? otherUserName = 'Pelapor',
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
          otherUser: User(id: 'other', name: otherUserName),
          canSend: canSend,
          readonlyReason: readonlyReason,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, initials) in const <(String?, String)>[
    ('Dorama [0.00.00.0.00]', 'D'),
    ('Dorama (IK-2B) Aster', 'DA'),
    ('[0.00.00.0.00]', '?'),
    ('', '?'),
    (null, '?'),
  ]) {
    testWidgets('chat header avatar renders $initials for "$name"', (
      tester,
    ) async {
      await _pumpChat(tester, _ReadOnlyApiClient(), otherUserName: name);

      final appBar = find.byType(AppBar);
      final avatar = find.descendant(
        of: appBar,
        matching: find.byType(CircleAvatar),
      );
      expect(
        find.descendant(of: avatar, matching: find.text(initials)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: appBar, matching: find.text(name ?? 'Unknown')),
        findsOneWidget,
      );
    });
  }

  for (final scenario in [
    (name: 'normal', claimStatus: 'pending', claimId: 'claim-one'),
    (name: 'returned', claimStatus: 'returned', claimId: 'claim-one'),
    (name: 'tanpa claim', claimStatus: null, claimId: null),
  ]) {
    testWidgets('${scenario.name} berhasil mengirim pesan', (tester) async {
      final api = _ReadOnlyApiClient(claimStatus: scenario.claimStatus);
      await _pumpChat(tester, api, claimId: scenario.claimId);

      await tester.enterText(find.byType(TextField).first, 'Pesan uji sukses');
      await tester.pump();
      final sendButton = find.ancestor(
        of: find.byIcon(Icons.send),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(sendButton).onPressed, isNotNull);
      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      expect(api.sendCalls, 1);
      expect(find.text('Pesan uji sukses'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
    });
  }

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

  testWidgets('mode read-only tetap menampilkan riwayat pesan', (tester) async {
    final api = _ReadOnlyApiClient(messages: [_message('Riwayat sebelumnya')]);
    await _pumpChat(
      tester,
      api,
      canSend: false,
      readonlyReason: 'claim_closed',
    );

    expect(find.text('Riwayat sebelumnya'), findsOneWidget);
    expect(
      find.text(
        'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
      ),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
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

  testWidgets('aksi tolak mengubah chat menjadi read-only di layar yang sama', (
    tester,
  ) async {
    final api = _ReadOnlyApiClient(
      claimStatus: 'pending',
      statusAfterClaimAction: 'rejected',
    );
    await _pumpChat(tester, api, claimId: 'claim-one');

    await tester.tap(find.text('Tidak cocok'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Ciri tidak sesuai');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Konfirmasi'));
    await tester.pumpAndSettle();

    expect(api.rejectCalls, 1);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(
      find.text(
        'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.',
      ),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.send), findsNothing);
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

  testWidgets('HTTP 422 user_blocked saat kirim mengubah layar read-only', (
    tester,
  ) async {
    final api = _ReadOnlyApiClient(sendFailureReason: 'user_blocked');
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
      find.text('Akunmu sedang dibatasi sehingga tidak bisa mengirim pesan.'),
      findsOneWidget,
    );
    expect(find.textContaining('Gagal mengirim pesan'), findsNothing);
  });
}
