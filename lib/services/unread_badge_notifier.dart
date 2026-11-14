import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/conversation.dart';

int sumUnreadCounts(Iterable<Conversation> conversations) =>
    conversations.fold<int>(
      0,
      (total, conversation) => total + conversation.unreadCount,
    );

String? formatUnreadBadgeCount(int? count) {
  if (count == null || count <= 0) return null;
  return count > 99 ? '99+' : '$count';
}

class UnreadBadgeNotifier extends ChangeNotifier {
  UnreadBadgeNotifier({
    required this.loadConversations,
  });

  final Future<List<Conversation>> Function() loadConversations;
  int? _count;
  int _latestRequest = 0;
  int _generation = 0;
  bool _disposed = false;
  bool _needsRetry = false;
  Future<void>? _inFlight;

  int? get count => _count;

  void reset() {
    if (_disposed) return;
    _generation++;
    _latestRequest++;
    final wasVisible = _count != null;
    _count = null;
    if (wasVisible) notifyListeners();
  }

  void updateCount(int count) {
    if (_disposed) return;
    if (count == _count) return;
    _count = count;
    notifyListeners();
  }

  Future<void> refresh() {
    if (_disposed) return Future.value();
    if (_inFlight != null) {
      _needsRetry = true;
      return _inFlight!;
    }

    final generation = _generation;
    final request = ++_latestRequest;
    final refreshFuture = _refreshOnce(generation: generation, request: request);
    _inFlight = refreshFuture;
    return refreshFuture;
  }

  Future<void> _refreshOnce({
    required int generation,
    required int request,
  }) async {
    try {
      final conversations = await loadConversations();
      if (_disposed || generation != _generation || request != _latestRequest) {
        return;
      }
      updateCount(sumUnreadCounts(conversations));
    } catch (_) {
      debugPrint('Gagal memperbarui jumlah pesan belum dibaca.');
      if (_disposed || generation != _generation || request != _latestRequest) {
        return;
      }
    } finally {
      _inFlight = null;
      if (_needsRetry) {
        _needsRetry = false;
        unawaited(refresh());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _inFlight = null;
    super.dispose();
  }
}
