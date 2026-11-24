import '../models/chat_message.dart';
import '../models/message_read_event.dart';

/// Holds chat messages for one conversation with dedup-by-id, deterministic
/// ordering and pagination bookkeeping. Widget-free so it is unit-testable.
class MessageStore {
  MessageStore({this.pageSize = 50});

  final int pageSize;
  final Map<String, ChatMessage> _byId = {};
  bool _hasMore = true;

  /// False once a page returned fewer rows than [pageSize].
  bool get hasMore => _hasMore;
  bool get isEmpty => _byId.isEmpty;
  int get length => _byId.length;
  bool contains(String id) => _byId.containsKey(id);

  /// Messages ascending by created_at (oldest first).
  List<ChatMessage> get sorted {
    final list = _byId.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// Newest message first, for a reverse ListView.
  List<ChatMessage> get sortedDesc => sorted.reversed.toList();

  /// Cursor for loading older pages: the oldest loaded message id.
  String? get oldestId => _byId.isEmpty ? null : sorted.first.id;

  /// Merge messages from any source (API page, Pusher event, resync).
  /// Dedups by id; later values win. Returns true when a new id was added.
  bool merge(Iterable<ChatMessage> messages) {
    var added = false;
    for (final m in messages) {
      if (!_byId.containsKey(m.id)) added = true;
      _byId[m.id] = m;
    }
    return added;
  }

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
      if (_byId.containsKey(id)) {
        updateReadAt(id, event.readAt);
        updated = true;
      }
    }
    return updated;
  }

  void clear() {
    _byId.clear();
    _hasMore = true;
  }
}
