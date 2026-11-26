import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

ChatMessage _serverMessage(
  String id,
  String text, {
  String senderId = 'me',
  DateTime? createdAt,
}) {
  final time = (createdAt ?? DateTime.now()).toUtc().toIso8601String();
  return ChatMessage.fromJson({
    'id': id,
    'conversation_id': 'conversation-one',
    'sender_id': senderId,
    'message': text,
    'created_at': time,
    'updated_at': time,
  });
}

DioException _sendFailure(int statusCode, {String? reason}) {
  final request = RequestOptions(
    path: '/conversations/conversation-one/messages',
  );
  return DioException(
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: statusCode,
      data: {
        'reason': ?reason,
        'message': 'Gagal mengirim pesan',
      },
    ),
  );
}

class _SendApi extends ApiClient {
  final List<ChatMessage> latestOnRetry = [];
  final List<Object> sendOutcomes = [];
  int getMessagesCalls = 0;
  int sendCalls = 0;

  @override
  Future<void> markConversationRead(String conversationId) async {}

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async {
    getMessagesCalls++;
    if (getMessagesCalls == 1) return const [];
    return latestOnRetry;
  }

  @override
  Future<ChatMessage> sendMessage(String conversationId, String message) async {
    sendCalls++;
    if (sendOutcomes.isEmpty) {
      return _serverMessage('server-$sendCalls', message);
    }
    final outcome = sendOutcomes.removeAt(0);
    if (outcome is Completer<ChatMessage>) return outcome.future;
    if (outcome is DioException) throw outcome;
    return outcome as ChatMessage;
  }
}

class _SendChatService extends ChatService {
  // The superclass uses a private field-formal parameter name.
  // ignore: use_super_parameters
  _SendChatService(ApiClient api) : super(api);

  final _messageController = StreamController<ChatMessage>.broadcast();

  void addMessage(ChatMessage message) => _messageController.add(message);

  @override
  Stream<ChatMessage> get messageStream => _messageController.stream;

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

  @override
  Future<void> dispose() async {
    await _messageController.close();
    await super.dispose();
  }
}

Future<_SendChatService> _pumpChat(WidgetTester tester, _SendApi api) async {
  late _SendChatService service;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>(
          create: (_) => service = _SendChatService(api),
          dispose: (_, value) => value.dispose(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api)..updateUser(User(id: 'me')),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChatScreen(
          conversationId: 'conversation-one',
          otherUser: User(id: 'other', name: 'Pelapor'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

Finder _sendButton() => find.ancestor(
  of: find.byIcon(Icons.send),
  matching: find.byType(IconButton),
);

Future<void> _sendText(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
  await tester.tap(_sendButton());
  await tester.pump();
}

void main() {
  testWidgets('send shows local message and clears input before HTTP returns', (
    tester,
  ) async {
    final api = _SendApi();
    final response = Completer<ChatMessage>();
    api.sendOutcomes.add(response);
    await _pumpChat(tester, api);

    await _sendText(tester, 'Pesan optimistis');

    expect(find.text('Pesan optimistis'), findsOneWidget);
    expect(find.text('Mengirim'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );

    response.complete(_serverMessage('server-1', 'Pesan optimistis'));
    await tester.pumpAndSettle();

    expect(find.text('Pesan optimistis'), findsOneWidget);
    expect(find.text('Mengirim'), findsNothing);
  });

  testWidgets('failed message stays visible and retry loads latest messages', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Pesan gagal');
    await tester.pumpAndSettle();

    expect(find.text('Pesan gagal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(api.getMessagesCalls, 2);
    expect(api.sendCalls, 2);
    expect(find.text('Pesan gagal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('retry reconciles an identical recent server message', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Sudah sampai');
    await tester.pumpAndSettle();
    api.latestOnRetry.add(_serverMessage('server-existing', 'Sudah sampai'));

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(api.sendCalls, 1);
    expect(find.text('Sudah sampai'), findsOneWidget);
    expect(find.text('Gagal mengirim'), findsNothing);
  });

  testWidgets(
    'event before HTTP response replaces the matching local message',
    (tester) async {
      final api = _SendApi();
      final response = Completer<ChatMessage>();
      api.sendOutcomes.add(response);
      final service = await _pumpChat(tester, api);
      await _sendText(tester, 'Satu pesan saja');
      expect(find.text('Mengirim'), findsOneWidget);

      final serverMessage = _serverMessage('server-event', 'Satu pesan saja');
      service.addMessage(serverMessage);
      await tester.pump();
      expect(find.text('Satu pesan saja'), findsOneWidget);
      expect(find.text('Mengirim'), findsNothing);

      response.complete(serverMessage);
      await tester.pumpAndSettle();
      expect(find.text('Satu pesan saja'), findsOneWidget);
    },
  );

  testWidgets('failed message can be deleted', (tester) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Hapus pesan gagal');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hapus'));
    await tester.pump();

    expect(find.text('Hapus pesan gagal'), findsNothing);
  });

  testWidgets('422 keeps message read-only without retry action', (
    tester,
  ) async {
    final api = _SendApi()
      ..sendOutcomes.add(_sendFailure(422, reason: 'claim_closed'));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Ditolak server');
    await tester.pumpAndSettle();

    expect(find.text('Ditolak server'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
    expect(find.text('Hapus'), findsOneWidget);
    expect(find.textContaining('claim telah ditolak'), findsOneWidget);
  });

  testWidgets('422 without a readonly reason keeps the composer and retry', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(422));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Pesan gagal divalidasi');
    await tester.pumpAndSettle();

    expect(find.text('Pesan gagal divalidasi'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);
  });
}
