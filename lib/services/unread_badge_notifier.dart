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
    required this.isSessionActive,
  });

  final Future<List<Conversation>> Function() loadConversations;
  final bool Function() isSessionActive;
  int? _count;
  int _latestRequest = 0;
  int _generation = 0;
  bool _disposed = false;
  bool _sessionEnded = false;
  int? _retryGeneration;
  bool _followUpUsed = false;
  Future<void>? _inFlight;

  int? get count => _count;

  void reset() {
    if (_disposed) return;
    _invalidateRequests();
    _clearCount();
  }

  void endSession() {
    if (_disposed) return;
    _sessionEnded = true;
    _invalidateRequests();
    _clearCount();
  }

  void startSession() {
    if (_disposed) return;
    _sessionEnded = false;
    _invalidateRequests();
    _clearCount();
  }

  void _invalidateRequests() {
    _generation++;
    _latestRequest++;
    _retryGeneration = null;
    _followUpUsed = false;
    _inFlight = null;
  }

  void _clearCount() {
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
    if (_disposed || _sessionEnded || !isSessionActive()) {
      return Future.value();
    }
    if (_inFlight != null) {
      if (!_followUpUsed) {
        _retryGeneration = _generation;
      }
      return _inFlight!;
    }

    _followUpUsed = false;
    final completion = Completer<void>();
    final generation = _generation;
    _inFlight = completion.future;
    unawaited(_runRefresh(completion, generation));
    return completion.future;
  }

  Future<void> _runRefresh(
    Completer<void> completion,
    int generation,
  ) async {
    try {
      await _refreshOnce(generation);
      while (!_disposed &&
          !_sessionEnded &&
          isSessionActive() &&
          generation == _generation &&
          identical(_inFlight, completion.future) &&
          _retryGeneration != null) {
        _retryGeneration = null;
        _followUpUsed = true;
        await _refreshOnce(generation);
      }
    } finally {
      if (identical(_inFlight, completion.future)) {
        _retryGeneration = null;
        _followUpUsed = false;
        _inFlight = null;
      }
      completion.complete();
    }
  }

  Future<void> _refreshOnce(int generation) async {
    final request = ++_latestRequest;
    try {
      final conversations = await loadConversations();
      if (_disposed ||
          _sessionEnded ||
          !isSessionActive() ||
          generation != _generation ||
          request != _latestRequest) {
        return;
      }
      _setCount(sumUnreadCounts(conversations));
    } catch (_) {
      debugPrint('Gagal memperbarui jumlah pesan belum dibaca.');
      if (_disposed ||
          _sessionEnded ||
          !isSessionActive() ||
          generation != _generation ||
          request != _latestRequest) {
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
