import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/widgets/quick_reply_chips.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _conversationId = 'conversation-one';
const _claimId = 'claim-one';
const _userId = 'receiver-one';
const _template = 'Barang ini warna dan mereknya apa?';

class _FakeApiClient extends ApiClient {
  _FakeApiClient({
    required this.claimStatus,
    required this.claimantId,
    required this.userId,
    this.rejectSends = false,
  });

  final ClaimStatus claimStatus;
  final String claimantId;
  final String userId;
  final bool rejectSends;
  final List<String> sentMessages = [];

  @override
  Future<Claim> getClaim(String id) async {
    return Claim.fromJson({
      'id': id,
      'claimant_id': claimantId,
      'status': claimStatus.toJson(),
      'reason': 'Tidak ditampilkan dalam chip',
      'found_report': {
        'id': 'found-report-one',
        'reporter_id': userId,
        'title': 'Barang temuan',
        'description': 'Barang',
        'category': 'lainnya',
        'found_date': '2026-11-20',
        'latitude': 0,
        'longitude': 0,
        'photo_urls': <String>[],
        'status': 'pending',
      },
    });
  }

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async {
    return [];
  }

  @override
  Future<ChatMessage> sendMessage(String conversationId, String message) async {
    sentMessages.add(message);
    if (rejectSends) {
      final requestOptions = RequestOptions(
        path: '/conversations/$conversationId/messages',
      );
      throw DioException(
        requestOptions: requestOptions,
        response: Response(
          requestOptions: requestOptions,
          statusCode: 422,
          data: {'message': 'Chat tidak dapat menerima pesan'},
        ),
      );
    }

    final now = DateTime.now();
    return ChatMessage(
      id: 'message-${sentMessages.length}',
      conversationId: conversationId,
      senderId: userId,
      message: message,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<void> markMessageRead(String messageId) async {}
}

class _FakeChatService extends ChatService {
  _FakeChatService(super._apiClient);

  @override
  Future<void> subscribe(String conversationId) async {}

  @override
  Future<void> unsubscribe(String conversationId) async {}
}

Future<_FakeApiClient> _pumpChat(
  WidgetTester tester, {
  ClaimStatus claimStatus = ClaimStatus.pending,
  String claimantId = 'claimant-one',
  String userId = _userId,
  bool rejectSends = false,
}) async {
  final api = _FakeApiClient(
    claimStatus: claimStatus,
    claimantId: claimantId,
    userId: userId,
    rejectSends: rejectSends,
  );
  final chatService = _FakeChatService(api);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await chatService.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>.value(value: chatService),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api)..updateUser(User(id: userId)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatScreen(
          conversationId: _conversationId,
          claimId: _claimId,
          otherUser: User(id: 'claimant-one', name: 'Pengguna lain'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Finder get _quickReplyChips => find.byType(QuickReplyChips);

void main() {
  testWidgets('penerima claim pending dapat melihat chip', (tester) async {
    await _pumpChat(tester);

    expect(_quickReplyChips, findsOneWidget);
  });

  testWidgets('chip tetap tampil saat draf kosong', (tester) async {
    await _pumpChat(tester);

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(_quickReplyChips, findsOneWidget);
  });

  testWidgets('pengaju claim pending tidak melihat chip', (tester) async {
    await _pumpChat(tester, claimantId: _userId);

    expect(_quickReplyChips, findsNothing);
  });

  testWidgets('penerima claim non-pending tidak melihat chip', (tester) async {
    await _pumpChat(tester, claimStatus: ClaimStatus.accepted);

    expect(_quickReplyChips, findsNothing);
  });

  testWidgets('HTTP 422 membuat chat read-only dan menghilangkan chip', (
    tester,
  ) async {
    final api = await _pumpChat(tester, rejectSends: true);
    await tester.enterText(find.byType(TextField), 'pesan uji');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(api.sentMessages, ['pesan uji']);
    expect(find.text('Chat ini tidak dapat menerima pesan.'), findsOneWidget);
    expect(_quickReplyChips, findsNothing);
  });

  testWidgets('tap chip mengisi input kosong, fokus, dan kursor di akhir', (
    tester,
  ) async {
    await _pumpChat(tester);

    await tester.tap(find.text(_template));
    await tester.pump();

    final input = tester.widget<TextField>(find.byType(TextField));
    expect(input.controller!.text, _template);
    expect(
      input.controller!.selection,
      TextSelection.collapsed(offset: _template.length),
    );
    expect(input.focusNode!.hasFocus, isTrue);
  });

  testWidgets('tap chip menambahkan template setelah draf pada baris baru', (
    tester,
  ) async {
    await _pumpChat(tester);

    await tester.enterText(find.byType(TextField), 'Draf awal');
    await tester.tap(find.text(_template));
    await tester.pump();

    final input = tester.widget<TextField>(find.byType(TextField));
    final expected = 'Draf awal\n$_template';
    expect(input.controller!.text, expected);
    expect(
      input.controller!.selection,
      TextSelection.collapsed(offset: expected.length),
    );
  });

  testWidgets('tap chip tidak memanggil sendMessage', (tester) async {
    final api = await _pumpChat(tester);

    await tester.tap(find.text(_template));
    await tester.pump();

    expect(api.sentMessages, isEmpty);
  });

  testWidgets('menekan tombol kirim mengirim teks input tepat satu kali', (
    tester,
  ) async {
    final api = await _pumpChat(tester);

    await tester.tap(find.text(_template));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(api.sentMessages, [_template]);
  });

  testWidgets(
    'template maksimal enam dan tanpa foto, gambar, atau alasan claim',
    (tester) async {
      await _pumpChat(tester);

      final templates = QuickReplyChips.templates;
      expect(templates, isNotEmpty);
      expect(templates.length, lessThanOrEqualTo(6));
      for (final template in templates) {
        final normalized = template.toLowerCase();
        expect(normalized, isNot(contains('foto')));
        expect(normalized, isNot(contains('gambar')));
        expect(normalized, isNot(contains('alasan claim')));
      }
      expect(_quickReplyChips, findsOneWidget);
    },
  );
}
