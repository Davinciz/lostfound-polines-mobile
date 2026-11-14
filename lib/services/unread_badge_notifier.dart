import 'package:flutter/foundation.dart';

import '../models/conversation.dart';

int sumUnreadCounts(Iterable<Conversation> conversations) =>
    conversations.fold<int>(
      0,
      (total, conversation) => total + conversation.unreadCount,
    );

String? formatUnreadBadgeCount(int count) {
  if (count <= 0) return null;
  return count > 99 ? '99+' : '$count';
}

class UnreadBadgeNotifier extends ChangeNotifier {
  UnreadBadgeNotifier({
    required this.loadConversations,
  });

  final Future<List<Conversation>> Function() loadConversations;
  int _count = 0;
  int _latestRequest = 0;
  bool _disposed = false;

  int get count => _count;

  void updateCount(int count) {
    if (_disposed) return;
    _latestRequest++;
    if (count == _count) return;
    _count = count;
    notifyListeners();
  }

  Future<void> refresh() async {
    final request = ++_latestRequest;
    try {
      final conversations = await loadConversations();
      if (_disposed || request != _latestRequest) return;
      updateCount(sumUnreadCounts(conversations));
    } catch (_) {
      debugPrint('Gagal memperbarui jumlah pesan belum dibaca.');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
