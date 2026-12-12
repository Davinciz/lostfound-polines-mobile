import 'dart:convert';

class MessageReadEvent {
  const MessageReadEvent({
    required this.conversationId,
    required this.readerId,
    required this.messageIds,
    required this.readAt,
  });

  final String conversationId;
  final String readerId;
  final List<String> messageIds;
  final DateTime readAt;

  static MessageReadEvent parsePayload(String payload) {
    return MessageReadEvent.fromJson(
      jsonDecode(payload) as Map<String, dynamic>,
    );
  }

  factory MessageReadEvent.fromJson(Map<String, dynamic> json) {
    return MessageReadEvent(
      conversationId: json['conversation_id'] as String,
      readerId: json['reader_id'] as String,
      messageIds: (json['message_ids'] as List).cast<String>(),
      readAt: DateTime.parse(json['read_at'] as String).toLocal(),
    );
  }
}
