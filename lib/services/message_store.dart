import '../models/chat_message.dart';
import '../models/message_read_event.dart';

/// Holds chat messages for one conversation with dedup-by-id, deterministic
/// ordering and pagination bookkeeping. Widget-free so it is unit-testable.
class MessageStore {
  MessageStore({this.pageSize = 50});

  final int pageSize;
  final Map<String, ChatMessage> _byId = {};
  final Map<String, ({DateTime readAt, String senderId})> _pendingReceipts = {};
  final Set<String> _processedSentEventIds = {};
  bool _hasMore = true;

  /// False once a page returned fewer rows than [pageSize].
  bool get hasMore => _hasMore;
  bool get isEmpty => _byId.isEmpty;
  int get length => _byId.length;
  bool contains(String id) => _byId.containsKey(id);
  bool hasProcessedSend(String id) => _processedSentEventIds.contains(id);

  /// Messages ascending by created_at (oldest first).
  List<ChatMessage> get sorted {
    final list = _byId.values.toList()
      ..sort((a, b) {
        if (a.isLocal != b.isLocal) return a.isLocal ? 1 : -1;
        return a.createdAt.compareTo(b.createdAt);
      });
    return list;
  }

  /// Newest message first, for a reverse ListView.
  List<ChatMessage> get sortedDesc => sorted.reversed.toList();

  /// Cursor for loading older pages: the oldest loaded message id.
  String? get oldestId => _byId.isEmpty ? null : sorted.first.id;

  /// Merge messages from any source (API page, Pusher event, resync).
  /// Dedups by id and retains the read marker once set.
  /// Returns true when a new id was added.
  bool merge(Iterable<ChatMessage> messages) {
    var added = false;
    for (final m in messages) {
      final previous = _byId[m.id];
      if (previous == null) added = true;
      final receipt = _pendingReceipts.remove(m.id);
      _byId[m.id] = m.copyWith(
        readAt:
            previous?.readAt ??
            m.readAt ??
            (receipt?.senderId == m.senderId ? receipt?.readAt : null),
      );
    }
    return added;
  }

  /// Replace an optimistic message after its HTTP request succeeds.
  void replaceLocalWithServer(String localId, ChatMessage serverMessage) {
    _byId.remove(localId);
    _processedSentEventIds.add(serverMessage.id);
    merge([serverMessage]);
  }

  /// Merge a realtime message, reconciling the oldest matching pending send.
  /// Returns true if a message was added, reconciled or marked as read.
  bool mergeIncomingMessage(
    ChatMessage message, {
    required String currentUserId,
    void Function(ChatMessage)? onReconciled,
  }) {
    final previous = _byId[message.id];
    if (!_processedSentEventIds.add(message.id)) {
      if (previous == null) return false;
      merge([message]);
      return previous.readAt != _byId[message.id]?.readAt;
    }
    var removedPending = false;
    if (message.senderId == currentUserId) {
      final pending = sorted.where(
        (candidate) =>
            candidate.isLocal &&
            candidate.senderId == currentUserId &&
            (candidate.deliveryStatus == MessageDeliveryStatus.sending ||
                (candidate.hasImage &&
                    candidate.deliveryStatus ==
                        MessageDeliveryStatus.failed)) &&
            candidate.hasImage == message.hasImage &&
            candidate.message == message.message,
      );
      if (pending.isNotEmpty) {
        // An active send takes precedence over an earlier failed attachment
        // with the same caption. Match the oldest eligible send.
        final matched = pending.firstWhere(
          (candidate) =>
              candidate.deliveryStatus == MessageDeliveryStatus.sending,
          orElse: () => pending.first,
        );
        _byId.remove(matched.id);
        onReconciled?.call(matched);
        removedPending = true;
      }
    }
    return merge([message]) ||
        removedPending ||
        previous?.readAt != _byId[message.id]?.readAt;
  }

  void setDeliveryStatus(String id, MessageDeliveryStatus status) {
    final message = _byId[id];
    if (message == null) return;
    _byId[id] = message.copyWith(deliveryStatus: status);
  }

  void remove(String id) => _byId.remove(id);

  /// Merge a fetched page and update [hasMore].
  void addPage(Iterable<ChatMessage> page) {
    final list = page.toList();
    merge(list);
    _hasMore = list.length >= pageSize;
  }

  /// Local read marker after a successful PATCH.
  void updateReadAt(String id, DateTime readAt) {
    final m = _byId[id];
    if (m == null) return;
    _byId[id] = m.copyWith(readAt: readAt);
  }

  /// Apply a receipt from another participant to the messages it names.
  bool applyReadEvent(MessageReadEvent event, {required String currentUserId}) {
    if (event.readerId == currentUserId) return false;
    var updated = false;
    for (final id in event.messageIds) {
      final message = _byId[id];
      if (message == null) {
        _pendingReceipts.putIfAbsent(
          id,
          () => (readAt: event.readAt, senderId: currentUserId),
        );
      } else if (message.senderId == currentUserId && message.readAt == null) {
        updateReadAt(id, event.readAt);
        updated = true;
      }
    }
    return updated;
  }

  void clear() {
    _byId.clear();
    _pendingReceipts.clear();
    _processedSentEventIds.clear();
    _hasMore = true;
  }
}
