import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/user.dart';

void main() {
  group('Conversation.fromJson', () {
    test('parse complete conversation', () {
      final json = {
        'id': 'conv-123',
        'other_user': {
          'id': 'user-456',
          'name': 'John Doe',
          'email': 'demo3@example.test',
        },
        'last_message': {
          'id': 'msg-789',
          'conversation_id': 'conv-123',
          'sender_id': 'user-456',
          'message': 'Hello',
          'read_at': null,
          'created_at': '2026-10-18T08:00:00Z',
          'updated_at': '2026-10-18T08:00:00Z',
        },
        'unread_count': 3,
        'created_at': '2026-10-17T10:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      };

      final conversation = Conversation.fromJson(json);

      expect(conversation.id, 'conv-123');
      expect(conversation.otherUser.id, 'user-456');
      expect(conversation.otherUser.name, 'John Doe');
      expect(conversation.lastMessage, isNotNull);
      expect(conversation.lastMessage!.message, 'Hello');
      expect(conversation.unreadCount, 3);
    });

    test('parse conversation with null last_message', () {
      final json = {
        'id': 'conv-123',
        'other_user': {
          'id': 'user-456',
          'name': 'Jane',
          'email': 'demo11@example.test',
        },
        'last_message': null,
        'unread_count': 0,
        'created_at': '2026-10-17T10:00:00Z',
        'updated_at': '2026-10-17T10:00:00Z',
      };

      final conversation = Conversation.fromJson(json);

      expect(conversation.id, 'conv-123');
      expect(conversation.lastMessage, isNull);
      expect(conversation.unreadCount, 0);
    });

    test('handle missing fields with defaults', () {
      final json = {
        'id': 'conv-123',
        'other_user': {
          'id': 'user-456',
          'name': 'Test',
          'email': 'demo12@example.test',
        },
      };

      final conversation = Conversation.fromJson(json);

      expect(conversation.id, 'conv-123');
      expect(conversation.lastMessage, isNull);
      expect(conversation.unreadCount, 0);
    });
  });

  group('ChatMessage.fromJson', () {
    test('parse complete message', () {
      final json = {
        'id': 'msg-123',
        'conversation_id': 'conv-456',
        'sender_id': 'user-789',
        'message': 'Test message',
        'read_at': '2026-10-18T09:00:00Z',
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
        'sender': {
          'id': 'user-789',
          'name': 'Sender Name',
          'email': 'demo13@example.test',
        },
      };

      final message = ChatMessage.fromJson(json);

      expect(message.id, 'msg-123');
      expect(message.conversationId, 'conv-456');
      expect(message.senderId, 'user-789');
      expect(message.message, 'Test message');
      expect(message.readAt, isNotNull);
      expect(message.sender, isNotNull);
      expect(message.sender!.name, 'Sender Name');
    });

    test('parse message with null read_at and sender', () {
      final json = {
        'id': 'msg-123',
        'conversation_id': 'conv-456',
        'sender_id': 'user-789',
        'message': 'Unread message',
        'read_at': null,
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      };

      final message = ChatMessage.fromJson(json);

      expect(message.id, 'msg-123');
      expect(message.message, 'Unread message');
      expect(message.readAt, isNull);
      expect(message.sender, isNull);
    });

    test('handle empty strings', () {
      final json = {
        'id': 'msg-123',
        'conversation_id': 'conv-456',
        'sender_id': 'user-789',
        'message': '',
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      };

      final message = ChatMessage.fromJson(json);

      expect(message.message, '');
    });
  });

  group('Message deduplication and sorting', () {
    test('dedup by id in map', () {
      final messagesMap = <String, ChatMessage>{};

      final msg1 = ChatMessage(
        id: 'msg-1',
        conversationId: 'conv-1',
        senderId: 'user-1',
        message: 'First',
        createdAt: DateTime.parse('2026-10-18T08:00:00Z'),
        updatedAt: DateTime.parse('2026-10-18T08:00:00Z'),
      );

      final msg1Duplicate = ChatMessage(
        id: 'msg-1',
        conversationId: 'conv-1',
        senderId: 'user-1',
        message: 'First (duplicate)',
        createdAt: DateTime.parse('2026-10-18T08:00:00Z'),
        updatedAt: DateTime.parse('2026-10-18T08:00:00Z'),
      );

      messagesMap[msg1.id] = msg1;
      messagesMap[msg1Duplicate.id] = msg1Duplicate;

      expect(messagesMap.length, 1);
      expect(messagesMap['msg-1']!.message, 'First (duplicate)');
    });

    test('sort messages by created_at ascending', () {
      final messages = [
        ChatMessage(
          id: 'msg-3',
          conversationId: 'conv-1',
          senderId: 'user-1',
          message: 'Third',
          createdAt: DateTime.parse('2026-10-18T08:02:00Z'),
          updatedAt: DateTime.parse('2026-10-18T08:02:00Z'),
        ),
        ChatMessage(
          id: 'msg-1',
          conversationId: 'conv-1',
          senderId: 'user-1',
          message: 'First',
          createdAt: DateTime.parse('2026-10-18T08:00:00Z'),
          updatedAt: DateTime.parse('2026-10-18T08:00:00Z'),
        ),
        ChatMessage(
          id: 'msg-2',
          conversationId: 'conv-1',
          senderId: 'user-1',
          message: 'Second',
          createdAt: DateTime.parse('2026-10-18T08:01:00Z'),
          updatedAt: DateTime.parse('2026-10-18T08:01:00Z'),
        ),
      ];

      messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      expect(messages[0].message, 'First');
      expect(messages[1].message, 'Second');
      expect(messages[2].message, 'Third');
    });

    test('merge messages from event and API response', () {
      final messagesMap = <String, ChatMessage>{};

      // Simulate API response
      final apiMessages = [
        ChatMessage(
          id: 'msg-1',
          conversationId: 'conv-1',
          senderId: 'user-1',
          message: 'From API',
          createdAt: DateTime.parse('2026-10-18T08:00:00Z'),
          updatedAt: DateTime.parse('2026-10-18T08:00:00Z'),
        ),
      ];

      for (final msg in apiMessages) {
        messagesMap[msg.id] = msg;
      }

      // Simulate event with same message
      final eventMessage = ChatMessage(
        id: 'msg-1',
        conversationId: 'conv-1',
        senderId: 'user-1',
        message: 'From event',
        createdAt: DateTime.parse('2026-10-18T08:00:00Z'),
        updatedAt: DateTime.parse('2026-10-18T08:00:00Z'),
      );

      messagesMap[eventMessage.id] = eventMessage;

      expect(messagesMap.length, 1);
    });
  });
}
