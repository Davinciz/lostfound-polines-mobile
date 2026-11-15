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
  int? _retryGeneration;
  bool _followUpUsed = false;
  Future<void>? _inFlight;

  int? get count => _count;

  void reset() {
    if (_disposed) return;
    _generation++;
    _latestRequest++;
    _retryGeneration = null;
    final wasVisible = _count != null;
    _count = null;
    if (wasVisible) notifyListeners();
  }

  void updateCount(int count) {
    if (_disposed) return;
    _latestRequest++;
    _setCount(count);
  }

  void _setCount(int count) {
    if (count == _count) return;
    _count = count;
    notifyListeners();
  }

  Future<void> refresh() {
    if (_disposed) return Future.value();
    if (_inFlight != null) {
      if (!_followUpUsed) {
        _retryGeneration = _generation;
      }
      return _inFlight!;
    }

    _followUpUsed = false;
    final completion = Completer<void>();
    _inFlight = completion.future;
    unawaited(_runRefresh(completion));
    return completion.future;
  }

  Future<void> _runRefresh(Completer<void> completion) async {
    try {
      await _refreshOnce();
      while (!_disposed && _retryGeneration != null) {
        _retryGeneration = null;
        _followUpUsed = true;
        await _refreshOnce();
      }
    } finally {
      _retryGeneration = null;
      _followUpUsed = false;
      _inFlight = null;
      completion.complete();
    }
  }

  Future<void> _refreshOnce() async {
    final generation = _generation;
    final request = ++_latestRequest;
    try {
      final conversations = await loadConversations();
      if (_disposed || generation != _generation || request != _latestRequest) {
        return;
      }
      _setCount(sumUnreadCounts(conversations));
    } catch (_) {
      debugPrint('Gagal memperbarui jumlah pesan belum dibaca.');
      if (_disposed || generation != _generation || request != _latestRequest) {
        return;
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
