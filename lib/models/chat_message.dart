import 'user.dart';

enum MessageDeliveryStatus {
  sent,
  queued,
  sending,
  failed,
  failedReadOnly,
  failedValidation,
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String message;
  final String? imageUrl;
  final String? localImagePath;
  final bool hasImage;
  final DateTime? readAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final User? sender;
  final MessageDeliveryStatus deliveryStatus;

  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.message,
    this.imageUrl,
    this.localImagePath,
    bool hasImage = false,
    this.readAt,
    required this.createdAt,
    required this.updatedAt,
    this.sender,
    this.deliveryStatus = MessageDeliveryStatus.sent,
  }) : hasImage =
           hasImage ||
           (imageUrl?.isNotEmpty ?? false) ||
           localImagePath != null;

  bool get isLocal => id.startsWith('local-');

  ChatMessage copyWith({
    DateTime? readAt,
    MessageDeliveryStatus? deliveryStatus,
  }) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      message: message,
      imageUrl: imageUrl,
      localImagePath: localImagePath,
      hasImage: hasImage,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      sender: sender,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String? ?? '',
      conversationId: json['conversation_id'] as String? ?? '',
      senderId: json['sender_id'] as String? ?? '',
      message: json['message'] as String? ?? '',
      imageUrl: json['image_url'] as String?,
      hasImage: json['has_image'] == true,
      readAt: json['read_at'] != null
          ? DateTime.parse(json['read_at'] as String).toLocal()
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toLocal()
          : DateTime.now(),
      sender: json['sender'] != null
          ? User.fromJson(json['sender'] as Map<String, dynamic>)
          : null,
    );
  }
}
