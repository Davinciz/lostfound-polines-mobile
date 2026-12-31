import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/message_read_event.dart';
import 'package:campus_lostfound_mobile/services/message_store.dart';

ChatMessage _msg(
  String id, {
  String conversationId = 'conv-1',
  String senderId = 'user-1',
  String text = 'text',
  String createdAt = '2026-10-18T08:00:00Z',
  String? readAt,
}) {
  return ChatMessage.fromJson({
    'id': id,
    'conversation_id': conversationId,
    'sender_id': senderId,
    'message': text,
    'read_at': readAt,
    'created_at': createdAt,
    'updated_at': createdAt,
  });
}

void main() {
  group('Conversation.fromJson', () {
    test('parses GET response with other_user', () {
      final conversation = Conversation.fromJson({
        'id': 'conv-123',
        'other_user': {
          'id': 'user-456',
          'name': 'John Doe',
          'email': 'demo1@example.test',
        },
        'last_message': {
          'id': 'msg-789',
          'conversation_id': 'conv-123',
          'sender_id': 'user-456',
          'message': 'Hello',
          'created_at': '2026-10-18T08:00:00Z',
          'updated_at': '2026-10-18T08:00:00Z',
        },
        'unread_count': 3,
        'created_at': '2026-10-17T10:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      });

      expect(conversation.id, 'conv-123');
      expect(conversation.otherUser.name, 'John Doe');
      expect(conversation.lastMessage!.message, 'Hello');
      expect(conversation.unreadCount, 3);
    });

    test('parses POST response using user1/user2 (no other_user)', () {
      final json = {
        'id': 'conv-1',
        'user1_id': 'me',
        'user2_id': 'them',
        'user1': {'id': 'me', 'name': 'Me', 'email': 'demo2@example.test'},
        'user2': {'id': 'them', 'name': 'Them', 'email': 'demo3@example.test'},
        'claim_id': null,
        'lost_report_id': 'rep-1',
        'found_report_id': null,
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      };

      final conversation = Conversation.fromJson(json, currentUserId: 'me');

      expect(conversation.id, 'conv-1');
      expect(conversation.otherUser.id, 'them');
      expect(conversation.otherUser.name, 'Them');
    });

    test('POST response without currentUserId falls back to user2', () {
      final conversation = Conversation.fromJson({
        'id': 'conv-1',
        'user1': {'id': 'me', 'name': 'Me'},
        'user2': {'id': 'them', 'name': 'Them'},
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      });

      expect(conversation.otherUser.id, 'them');
    });

    test('handles missing other_user and user1/user2', () {
      final conversation = Conversation.fromJson({'id': 'conv-1'});
      expect(conversation.id, 'conv-1');
      expect(conversation.lastMessage, isNull);
      expect(conversation.unreadCount, 0);
      expect(conversation.otherUser.name, 'Unknown');
      expect(conversation.canSend, isTrue);
      expect(conversation.readonlyReason, isNull);
    });

    test('parses read-only fields and tolerates older response shapes', () {
      final closed = Conversation.fromJson({
        'id': 'closed',
        'can_send': false,
        'readonly_reason': 'claim_closed',
      });
      final blocked = Conversation.fromJson({
        'id': 'blocked',
        'can_send': false,
        'readonly_reason': 'user_blocked',
      });

      expect(closed.canSend, isFalse);
      expect(closed.readonlyReason, 'claim_closed');
      expect(blocked.canSend, isFalse);
      expect(blocked.readonlyReason, 'user_blocked');
      expect(Conversation.fromJson({'id': 'old'}).canSend, isTrue);
      expect(Conversation.fromJson({'id': 'old'}).readonlyReason, isNull);
    });
  });

  group('DateTime parsing is local', () {
    test('conversation timestamps from "Z" are local', () {
      final conversation = Conversation.fromJson({
        'id': 'conv-1',
        'other_user': {'id': 'u', 'name': 'U'},
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      });
      expect(conversation.createdAt.isUtc, isFalse);
      expect(conversation.updatedAt.isUtc, isFalse);
    });

    test('message timestamps from "Z" are local', () {
      final message = _msg(
        'msg-1',
        createdAt: '2026-10-18T08:00:00Z',
        readAt: '2026-10-18T09:00:00Z',
      );
      expect(message.createdAt.isUtc, isFalse);
      expect(message.readAt!.isUtc, isFalse);
    });
  });

  group('ChatMessage.fromJson', () {
    test('parses complete message', () {
      final message = ChatMessage.fromJson({
        'id': 'msg-123',
        'conversation_id': 'conv-456',
        'sender_id': 'user-789',
        'message': 'Test message',
        'read_at': '2026-10-18T09:00:00Z',
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
        'sender': {'id': 'user-789', 'name': 'Sender'},
      });

      expect(message.id, 'msg-123');
      expect(message.senderId, 'user-789');
      expect(message.message, 'Test message');
      expect(message.readAt, isNotNull);
      expect(message.sender!.name, 'Sender');
    });

    test('null read_at and sender tolerate', () {
      final message = ChatMessage.fromJson({
        'id': 'msg-123',
        'conversation_id': 'conv-456',
        'sender_id': 'user-789',
        'message': 'Unread',
        'created_at': '2026-10-18T08:00:00Z',
        'updated_at': '2026-10-18T08:00:00Z',
      });
      expect(message.readAt, isNull);
      expect(message.sender, isNull);
    });
  });

  group('MessageStore', () {
    test('dedups by id, later value wins', () {
      final store = MessageStore();
      store.merge([_msg('m1', text: 'first')]);
      store.merge([_msg('m1', text: 'updated')]);

      expect(store.length, 1);
      expect(store.sorted.single.message, 'updated');
    });

    test('sorts ascending by created_at', () {
      final store = MessageStore();
      store.merge([
        _msg('m3', createdAt: '2026-10-18T08:02:00Z'),
        _msg('m1', createdAt: '2026-10-18T08:00:00Z'),
        _msg('m2', createdAt: '2026-10-18T08:01:00Z'),
      ]);

      expect(store.sorted.map((m) => m.id).toList(), ['m1', 'm2', 'm3']);
      expect(store.sortedDesc.map((m) => m.id).toList(), ['m3', 'm2', 'm1']);
    });

    test('cursor is the OLDEST message id', () {
      final store = MessageStore();
      store.merge([
        _msg('m3', createdAt: '2026-10-18T08:02:00Z'),
        _msg('m1', createdAt: '2026-10-18T08:00:00Z'),
        _msg('m2', createdAt: '2026-10-18T08:01:00Z'),
      ]);

      expect(store.oldestId, 'm1');
    });

    test('hasMore false when page smaller than pageSize', () {
      final store = MessageStore(pageSize: 50);
      store.addPage(List.generate(50, (i) => _msg('m$i')));
      expect(store.hasMore, isTrue);

      store.addPage(List.generate(10, (i) => _msg('p$i')));
      expect(store.hasMore, isFalse);
    });

    test('merge (event/resync) does not change hasMore', () {
      final store = MessageStore(pageSize: 50);
      store.addPage(List.generate(10, (i) => _msg('m$i')));
      expect(store.hasMore, isFalse);

      store.merge([_msg('event-1')]);
      expect(store.hasMore, isFalse);
    });

    test('merge reports whether a new id was added', () {
      final store = MessageStore();
      expect(store.merge([_msg('m1')]), isTrue);
      expect(store.merge([_msg('m1')]), isFalse);
    });

    test('merges POST response and event for the same id', () {
      final store = MessageStore(pageSize: 50);
      final fromPost = _msg('m1', text: 'from POST');
      final fromEvent = _msg('m1', text: 'from event');

      store.merge([fromPost]);
      store.merge([fromEvent]);

      expect(store.length, 1);
      expect(store.sorted.single.message, 'from event');
    });

    test('updateReadAt replaces readAt for a known id', () {
      final store = MessageStore();
      store.merge([_msg('m1')]);
      expect(store.sorted.single.readAt, isNull);

      final now = DateTime.now();
      store.updateReadAt('m1', now);
      expect(store.sorted.single.readAt, isNotNull);
    });

    test('MessageRead event updates listed messages for another reader', () {
      final store = MessageStore();
      store.merge([_msg('m1'), _msg('m2'), _msg('m3')]);
      final readAt = DateTime.parse('2026-11-23T08:30:00Z').toLocal();
      final event = MessageReadEvent(
        conversationId: 'conv-1',
        readerId: 'user-2',
        messageIds: ['m1', 'm3'],
        readAt: readAt,
      );

      expect(store.applyReadEvent(event, currentUserId: 'user-1'), isTrue);
      expect(store.sorted[0].readAt, readAt);
      expect(store.sorted[1].readAt, isNull);
      expect(store.sorted[2].readAt, readAt);
    });

    test('MessageRead event from current user is ignored', () {
      final store = MessageStore();
      store.merge([_msg('m1')]);
      final event = MessageReadEvent(
        conversationId: 'conv-1',
        readerId: 'user-1',
        messageIds: ['m1'],
        readAt: DateTime.now(),
      );

      expect(store.applyReadEvent(event, currentUserId: 'user-1'), isFalse);
      expect(store.sorted.single.readAt, isNull);
    });

    test(
      'queued receipts apply only to own messages and survive older pages',
      () {
        final store = MessageStore();
        final readAt = DateTime.parse('2026-11-23T08:30:00Z');
        final mine = _msg('mine', senderId: 'user-1');
        final peer = _msg('peer', senderId: 'user-2');
        final receipt = MessageReadEvent(
          conversationId: 'conv-1',
          readerId: 'user-2',
          messageIds: ['mine', 'peer'],
          readAt: readAt,
        );

        store.applyReadEvent(receipt, currentUserId: 'user-1');
        store.merge([mine, peer]);
        store.addPage([mine, peer]);

        final byId = {for (final message in store.sorted) message.id: message};
        expect(byId['mine']?.readAt, readAt);
        expect(byId['peer']?.readAt, isNull);
      },
    );

    test('clear also removes receipts for messages that never arrived', () {
      final store = MessageStore();
      store.applyReadEvent(
        MessageReadEvent(
          conversationId: 'conv-1',
          readerId: 'user-2',
          messageIds: ['m1'],
          readAt: DateTime.now(),
        ),
        currentUserId: 'user-1',
      );

      store.clear();
      store.merge([_msg('m1', senderId: 'user-1')]);

      expect(store.sorted.single.readAt, isNull);
    });

    test('parses MessageRead event payload', () {
      final event = MessageReadEvent.parsePayload(
        '{"conversation_id":"conv-1","reader_id":"user-2",'
        '"message_ids":["m1","m2"],"read_at":"2026-11-23T08:30:00Z"}',
      );

      expect(event.conversationId, 'conv-1');
      expect(event.readerId, 'user-2');
      expect(event.messageIds, ['m1', 'm2']);
      expect(event.readAt.isUtc, isFalse);
    });

    test('local messages sort above newer server messages', () {
      final store = MessageStore();
      store.merge([
        _msg('server', createdAt: '2026-10-18T09:00:00Z'),
        ChatMessage(
          id: 'local-uuid',
          conversationId: 'conv-1',
          senderId: 'user-1',
          message: 'pending',
          createdAt: DateTime.parse('2026-10-18T08:00:00Z').toLocal(),
          updatedAt: DateTime.parse('2026-10-18T08:00:00Z').toLocal(),
          deliveryStatus: MessageDeliveryStatus.sending,
        ),
      ]);

      expect(store.sortedDesc.first.id, 'local-uuid');
    });

    test('self MessageSent replaces the oldest identical pending local', () {
      final store = MessageStore();
      ChatMessage local(String id, String createdAt) => ChatMessage(
        id: 'local-$id',
        conversationId: 'conv-1',
        senderId: 'user-1',
        message: 'sama',
        createdAt: DateTime.parse(createdAt).toLocal(),
        updatedAt: DateTime.parse(createdAt).toLocal(),
        deliveryStatus: MessageDeliveryStatus.sending,
      );
      store.merge([
        _msg('server-1', text: 'sama', senderId: 'user-1'),
        local('oldest', '2026-10-18T08:00:00Z'),
        local('newer', '2026-10-18T08:01:00Z'),
      ]);

      expect(
        store.mergeIncomingMessage(
          _msg('server-1', text: 'sama', senderId: 'user-1'),
          currentUserId: 'user-1',
        ),
        isTrue,
      );

      expect(store.contains('local-oldest'), isFalse);
      expect(store.contains('local-newer'), isTrue);
      expect(store.contains('server-1'), isTrue);
      store.mergeIncomingMessage(
        _msg('server-1', text: 'sama', senderId: 'user-1'),
        currentUserId: 'user-1',
      );
      expect(store.length, 2);
    });
  });
}
