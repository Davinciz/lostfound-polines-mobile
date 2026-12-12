import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _ReceiptApi extends ApiClient {
  _ReceiptApi({this.messages = const []});

  final List<ChatMessage> messages;
  int markReadCalls = 0;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async => messages;

  @override
  Future<void> markConversationRead(String conversationId) async {
    markReadCalls++;
  }
}

ChatMessage _message({
  required String id,
  required String senderId,
  String text = 'Pesan',
}) => ChatMessage.fromJson({
  'id': id,
  'conversation_id': 'conversation-one',
  'sender_id': senderId,
  'message': text,
  'created_at': '2026-11-24T08:00:00Z',
  'updated_at': '2026-11-24T08:00:00Z',
});

Future<void> _pumpChat(WidgetTester tester, _ReceiptApi api) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>(
          create: (_) => ChatService(api),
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
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('bulk mark-read call is debounced after opening', (tester) async {
    final api = _ReceiptApi(
      messages: [_message(id: 'in-1', senderId: 'other')],
    );
    await _pumpChat(tester, api);

    expect(api.markReadCalls, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.markReadCalls, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.markReadCalls, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.markReadCalls, 1);
  });
}
