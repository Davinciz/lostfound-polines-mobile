import 'user.dart';
import 'chat_message.dart';

class Conversation {
  final String id;
  final String? claimId;
  final User otherUser;
  final ChatMessage? lastMessage;
  final ConversationReport? reportContext;
  final int unreadCount;
  final bool canSend;
  final String? readonlyReason;
    final DateTime createdAt;
    final DateTime updatedAt;

    /// Arsip per pengguna (manual atau otomatis) — server yang memutuskan.
    final bool isArchived;

    Conversation({
      required this.id,
      this.claimId,
      required this.otherUser,
      this.lastMessage,
      this.reportContext,
      required this.unreadCount,
      this.canSend = true,
      this.readonlyReason,
      required this.createdAt,
      required this.updatedAt,
      this.isArchived = false,
    });

  /// Parses a conversation payload.
  ///
  /// GET /api/conversations returns `other_user`, but POST /api/conversations
  /// returns `user1`/`user2` instead. When only user1/user2 are present, the
  /// participant whose id differs from [currentUserId] is chosen as otherUser;
  /// absent a match, user2 (the counterpart of the creator) is used.
  factory Conversation.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    User? other = json['other_user'] != null
        ? User.fromJson(json['other_user'] as Map<String, dynamic>)
        : null;

    if (other == null && (json['user1'] != null || json['user2'] != null)) {
      final user1 = json['user1'] != null
          ? User.fromJson(json['user1'] as Map<String, dynamic>)
          : null;
      final user2 = json['user2'] != null
          ? User.fromJson(json['user2'] as Map<String, dynamic>)
          : null;

      if (currentUserId != null && user1 != null && user1.id == currentUserId) {
        other = user2 ?? user1;
      } else if (currentUserId != null &&
          user2 != null &&
          user2.id == currentUserId) {
        other = user1 ?? user2;
      } else {
        other = user2 ?? user1;
      }
    }

    return Conversation(
      id: json['id'] as String? ?? '',
      claimId: json['claim_id'] is String ? json['claim_id'] : null,
      reportContext: ConversationReport.tryParse(json['report_context']),
      otherUser:
          other ?? User(id: '', name: 'Unknown', email: 'unknown@example.invalid'),
      lastMessage: json['last_message'] != null
          ? ChatMessage.fromJson(json['last_message'] as Map<String, dynamic>)
          : null,
      unreadCount: json['unread_count'] as int? ?? 0,
      canSend: json['can_send'] is bool ? json['can_send'] as bool : true,
      readonlyReason: json['readonly_reason'] is String
          ? json['readonly_reason'] as String
          : null,
      isArchived: json['is_archived'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toLocal()
          : DateTime.now(),
    );
  }
}

/// Minimal server-provided reference to the report this conversation concerns.
class ConversationReport {
  final String id;
  final bool isLost;
  final String title;
  final String? code;
  final String? location;
  final String? photoUrl;

  const ConversationReport({
    required this.id,
    required this.isLost,
    required this.title,
    this.code,
    this.location,
    this.photoUrl,
  });

  static ConversationReport? tryParse(dynamic value) {
    if (value is! Map ||
        value['id'] is! String ||
        (value['id'] as String).isEmpty ||
        value['title'] is! String ||
        !['lost', 'found'].contains(value['type'])) {
      return null;
    }
    return ConversationReport(
      id: value['id'],
      isLost: value['type'] == 'lost',
      title: value['title'],
      code: value['code'] is String ? value['code'] : null,
      location: value['location_name'] is String
          ? value['location_name']
          : null,
      photoUrl: value['photo_url'] is String ? value['photo_url'] : null,
    );
  }
}
