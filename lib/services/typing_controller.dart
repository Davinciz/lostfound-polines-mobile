import 'dart:async';

import 'package:flutter/foundation.dart';

class TypingController {
  static const Duration throttleDuration = Duration(seconds: 3);
  static const Duration idleDuration = Duration(seconds: 4);
  static const Duration remoteExpiryDuration = Duration(seconds: 5);

  TypingController({
    required this._myUserId,
    required this._sendTyping,
    this._enabled = true,
  });

  final String _myUserId;
  final Future<void> Function(bool isTyping) _sendTyping;

  bool _enabled;
  bool _disposed = false;
  bool _isTypingSent = false;

  Timer? _throttleTimer;
  Timer? _idleTimer;
  Timer? _remoteExpiryTimer;

  final ValueNotifier<bool> _peerTyping = ValueNotifier<bool>(false);

  bool get enabled => _enabled;

  set enabled(bool value) {
    if (_disposed || _enabled == value) {
      return;
    }
    _enabled = value;
    if (!value) {
      _cancelAllTimers();
      _isTypingSent = false;
      _peerTyping.value = false;
    }
  }

  ValueListenable<bool> get peerTyping => _peerTyping;

  void onTextChanged(String text) {
    if (_disposed || !_enabled) {
      return;
    }
    if (text.trim().isEmpty) {
      onCleared();
      return;
    }
    if (_throttleTimer == null) {
      _isTypingSent = true;
      _throttleTimer = Timer(throttleDuration, () {
        _throttleTimer = null;
      });
      _dispatchSendTyping(true);
    }
    _idleTimer?.cancel();
    _idleTimer = Timer(idleDuration, _onIdleTimeout);
  }

  void onMessageSent() => _stopLocalTyping();

  void onCleared() => _stopLocalTyping();

  void _stopLocalTyping() {
    _idleTimer?.cancel();
    _idleTimer = null;
    _throttleTimer?.cancel();
    _throttleTimer = null;
    if (_disposed || !_enabled || !_isTypingSent) {
      return;
    }
    _isTypingSent = false;
    _dispatchSendTyping(false);
  }

  void _onIdleTimeout() {
    _idleTimer = null;
    if (_disposed || !_enabled || !_isTypingSent) {
      return;
    }
    _isTypingSent = false;
    _throttleTimer?.cancel();
    _throttleTimer = null;
    _dispatchSendTyping(false);
  }

  void onRemoteTyping(String userId, bool isTyping) {
    if (_disposed || !_enabled) {
      return;
    }
    if (userId == _myUserId) {
      return;
    }
    if (isTyping) {
      _peerTyping.value = true;
      _remoteExpiryTimer?.cancel();
      _remoteExpiryTimer = Timer(remoteExpiryDuration, () {
        _remoteExpiryTimer = null;
        if (_disposed) {
          return;
        }
        _peerTyping.value = false;
      });
    } else {
      _remoteExpiryTimer?.cancel();
      _remoteExpiryTimer = null;
      _peerTyping.value = false;
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _cancelAllTimers();
    _isTypingSent = false;
    _peerTyping.dispose();
  }

  void _cancelAllTimers() {
    _throttleTimer?.cancel();
    _throttleTimer = null;
    _idleTimer?.cancel();
    _idleTimer = null;
    _remoteExpiryTimer?.cancel();
    _remoteExpiryTimer = null;
  }

  void _dispatchSendTyping(bool isTyping) {
    unawaited(_safeSendTyping(isTyping));
  }

  Future<void> _safeSendTyping(bool isTyping) async {
    try {
      await _sendTyping(isTyping);
    } catch (_) {
      // Kegagalan sinyal typing didiamkan agar tidak mengganggu chat.
    }
  }
}
