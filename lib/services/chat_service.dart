import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

import '../api/api_client.dart';
import '../models/chat_message.dart';
import '../models/message_read_event.dart';
import '../screens/auth/auth_provider.dart';

typedef ChatTypingEvent = ({
  String conversationId,
  String userId,
  bool isTyping,
});

class _ChatSubscription {
  final owners = <Object>{};
  late final Future<void> ready;
}

/// Application-level Pusher client.
///
/// One instance lives for the whole session (provided via Provider). It is
/// initialized once after login and torn down on logout. Screens only
/// subscribe/unsubscribe their own conversation channel.
class ChatService with WidgetsBindingObserver implements AuthSessionLifecycle {
  ChatService(
    this._apiClient, {
    this._pusherKey = const String.fromEnvironment('PUSHER_APP_KEY'),
    this._pusherCluster = const String.fromEnvironment('PUSHER_CLUSTER'),
    this.isSessionActive,
  });

  final ApiClient _apiClient;
  final String _pusherKey;
  final String _pusherCluster;
  final bool Function()? isSessionActive;
  final PusherChannelsFlutter _pusher = PusherChannelsFlutter.getInstance();

  final _messageController = StreamController<(int, ChatMessage)>.broadcast();
  final _syncController =
      StreamController<(int, List<ChatMessage>)>.broadcast();
  final _messageReadController =
      StreamController<(int, MessageReadEvent)>.broadcast();
  final _typingController =
      StreamController<(int, ChatTypingEvent)>.broadcast();

  /// Realtime messages pushed by Pusher (event `MessageSent`).
  Stream<ChatMessage> get messageStream => _sessionEvents(_messageController);

  /// Batches fetched to fill gaps after reconnect/resume. Consumers merge
  /// them into their store (dedup by id) without scroll/read side effects.
  Stream<List<ChatMessage>> get syncStream => _sessionEvents(_syncController);

  /// Read receipts broadcast by Pusher (event `MessageRead`).
  Stream<MessageReadEvent> get messageReadStream =>
      _sessionEvents(_messageReadController);

  static const String _newMessageEvent = 'MessageSent';
  static const String _messageReadEvent = 'MessageRead';

  Stream<ChatTypingEvent> get typingStream => _sessionEvents(_typingController);

  static const String _typingEvent = 'client-typing';
  static const String _channelPrefix = 'private-conversation.';

  final _subscriptions = <String, _ChatSubscription>{};
  final _nativeChannels = <String>{};
  // The plugin may return from subscribe before Pusher authorizes the channel.
  final Set<String> _readyChannels = {};
  bool _initialized = false;
  bool _observing = false;
  bool _nativeStarted = false;
  bool _disposed = false;
  int _generation = 0;
  CancelToken _authorizationCancellation = CancelToken();
  Future<void>? _initFuture;
  Future<void>? _disconnectFuture;
  Future<void>? _nativeWork;

  bool _isCurrent(int generation) =>
      !_disposed &&
      generation == _generation &&
      (isSessionActive?.call() ?? true);

  bool _isReady(int generation) => _initialized && _isCurrent(generation);

  bool _hasOwners(String channelName) {
    if (!channelName.startsWith(_channelPrefix)) return false;
    final id = channelName.substring(_channelPrefix.length);
    return _subscriptions[id]?.owners.isNotEmpty == true;
  }

  Stream<T> _sessionEvents<T>(StreamController<(int, T)> controller) =>
      controller.stream
          .where((event) => _isReady(event.$1))
          .map((event) => event.$2);

  // Pusher's native client is a singleton. Finish older platform calls in
  // order so a delayed unsubscribe or disconnect cannot touch a new session.
  Future<void> _runNative(Future<void> Function() operation) {
    final previous = _nativeWork ?? Future<void>.value();
    final work = previous.then((_) => operation());
    final settled = work.then<void>((_) {}, onError: (_, _) {});
    _nativeWork = settled;
    unawaited(
      settled.then((_) {
        if (identical(_nativeWork, settled)) _nativeWork = null;
      }),
    );
    return work;
  }

  /// Initialize Pusher a single time for the app session. Idempotent.
  Future<void> ensureInitialized() {
    final generation = _generation;
    if (!_isCurrent(generation) || _initialized) return Future<void>.value();
    return _initFuture ??= _runNative(() => _initialize(generation))
        .whenComplete(() {
          if (generation == _generation) _initFuture = null;
        });
  }

  Future<void> _initialize(int generation) async {
    if (!_isCurrent(generation)) return;
    if (_pusherKey.isEmpty || _pusherCluster.isEmpty) {
      debugPrint('ChatService: Pusher credentials not provided');
      return;
    }

    try {
      _nativeStarted = true;
      await _pusher.init(
        apiKey: _pusherKey,
        cluster: _pusherCluster,
        onConnectionStateChange: (current, previous) =>
            _onConnectionStateChange(generation, current, previous),
        onError: (_, code, _) {
          if (_isCurrent(generation)) debugPrint('Pusher error (code: $code)');
        },
        onEvent: (event) => _onEvent(generation, event),
        onAuthorizer: (channel, socket, _) =>
            _onAuthorizer(generation, channel, socket),
        onSubscriptionSucceeded: (channelName, _) {
          if (_isReady(generation) && _hasOwners(channelName)) {
            _readyChannels.add(channelName);
          }
        },
      );
      if (!_isCurrent(generation)) return;
      await _pusher.connect();
      if (!_isCurrent(generation)) return;
      _initialized = true;
      if (!_observing) {
        WidgetsBinding.instance.addObserver(this);
        _observing = true;
      }
    } catch (_) {
      debugPrint('ChatService: Pusher initialization failed');
    }
  }

  Future<void> subscribe(String conversationId, {required Object owner}) {
    final generation = _generation;
    if (!_isCurrent(generation)) return Future<void>.value();
    final existing = _subscriptions[conversationId];
    if (existing != null) {
      existing.owners.add(owner);
      return existing.ready;
    }
    final subscription = _ChatSubscription()..owners.add(owner);
    _subscriptions[conversationId] = subscription;
    return subscription.ready = _subscribeChannel(
      generation,
      conversationId,
      subscription,
    );
  }

  Future<void> _subscribeChannel(
    int generation,
    String conversationId,
    _ChatSubscription subscription,
  ) async {
    await ensureInitialized();
    if (!_isCurrent(generation)) return;
    final channelName = '$_channelPrefix$conversationId';
    await _runNative(() async {
      if (_subscriptions[conversationId] != subscription) return;
      if (_isReady(generation) && subscription.owners.isNotEmpty) {
        try {
          _nativeChannels.add(channelName);
          await _pusher.subscribe(channelName: channelName);
          return;
        } catch (_) {
          debugPrint('ChatService: Pusher subscribe failed');
          await _unsubscribeNative(channelName);
        }
      }
      if (_subscriptions[conversationId] == subscription) {
        _subscriptions.remove(conversationId);
        _readyChannels.remove(channelName);
      }
    });
  }

  Future<void> unsubscribe(
    String conversationId, {
    required Object owner,
  }) async {
    final subscription = _subscriptions[conversationId];
    if (subscription == null ||
        !subscription.owners.remove(owner) ||
        subscription.owners.isNotEmpty) {
      return;
    }
    // Another route can claim the same channel while the plugin is subscribing.
    await subscription.ready;
    if (_subscriptions[conversationId] != subscription ||
        subscription.owners.isNotEmpty) {
      return;
    }
    _subscriptions.remove(conversationId);
    final channelName = '$_channelPrefix$conversationId';
    _readyChannels.remove(channelName);
    await _runNative(() => _unsubscribeNative(channelName));
  }

  Future<void> _unsubscribeNative(String channelName) async {
    if (!_nativeChannels.contains(channelName)) return;
    try {
      await _pusher.unsubscribe(channelName: channelName);
      _nativeChannels.remove(channelName);
    } catch (_) {
      debugPrint('ChatService: Pusher unsubscribe failed');
    }
  }

  Future<void> sendTyping(
    String conversationId, {
    required Object owner,
    required String userId,
    required bool isTyping,
  }) async {
    final channelName = '$_channelPrefix$conversationId';
    if (!_isReady(_generation) ||
        _subscriptions[conversationId]?.owners.contains(owner) != true ||
        !_readyChannels.contains(channelName) ||
        _pusher.getChannel(channelName) == null) {
      return;
    }

    try {
      await _pusher.trigger(
        PusherEvent(
          channelName: channelName,
          eventName: _typingEvent,
          data: jsonEncode({'user_id': userId, 'is_typing': isTyping}),
        ),
      );
    } catch (_) {
      // Client events may be disabled or the channel may be reconnecting.
    }
  }

  Future<dynamic> _onAuthorizer(
    int generation,
    String channelName,
    String socketId,
  ) async {
    bool canAuthorize() => _isReady(generation) && _hasOwners(channelName);
    if (!canAuthorize()) return null;
    final currentSocket = await _pusher.getSocketId();
    if (!canAuthorize() || currentSocket != socketId) return null;
    final response = await _apiClient.dio.post(
      '${ApiClient.baseUrl}/broadcasting/auth',
      data: {'socket_id': socketId, 'channel_name': channelName},
      cancelToken: _authorizationCancellation,
    );
    return canAuthorize() ? response.data : null;
  }

  void _onConnectionStateChange(
    int generation,
    String currentState,
    String? previousState,
  ) {
    if (!_isReady(generation)) return;
    debugPrint('Pusher state: $previousState -> $currentState');
    if (currentState != 'CONNECTED') _readyChannels.clear();
    if (currentState == 'CONNECTED' && previousState != null) {
      unawaited(_syncAll(generation));
    }
  }

  void _onEvent(int generation, PusherEvent event) {
    if (!_isReady(generation) ||
        !_readyChannels.contains(event.channelName) ||
        !_hasOwners(event.channelName)) {
      return;
    }
    if (event.eventName == _typingEvent) {
      _handleTypingEvent(generation, event);
      return;
    }
    if (event.eventName != _newMessageEvent &&
        event.eventName != _messageReadEvent) {
      return;
    }
    try {
      final data = jsonDecode(event.data) as Map<String, dynamic>;
      if (event.eventName == _newMessageEvent) {
        _messageController.add((generation, ChatMessage.fromJson(data)));
      } else {
        _messageReadController.add((
          generation,
          MessageReadEvent.fromJson(data),
        ));
      }
    } catch (_) {
      debugPrint('ChatService: malformed ${event.eventName} event');
    }
  }

  void _handleTypingEvent(int generation, PusherEvent event) {
    final conversationId = event.channelName.substring(_channelPrefix.length);

    try {
      final data = event.data is String ? jsonDecode(event.data) : event.data;
      if (data is! Map) return;
      final userId = data['user_id'];
      final isTyping = data['is_typing'];
      if (userId is! String || userId.isEmpty || isTyping is! bool) return;
      _typingController.add((
        generation,
        (conversationId: conversationId, userId: userId, isTyping: isTyping),
      ));
    } catch (_) {
      // Ignore malformed client events.
    }
  }

  /// Fetch the latest messages for every subscribed conversation and emit
  /// them on [syncStream] so the open screen can fill gaps.
  Future<void> _syncAll(int generation) async {
    for (final entry in _subscriptions.entries.toList()) {
      if (!_isReady(generation)) return;
      if (entry.value.owners.isEmpty) continue;
      try {
        final messages = await _apiClient.getMessages(entry.key, limit: 30);
        if (!_isReady(generation)) return;
        if (messages.isNotEmpty &&
            _subscriptions[entry.key] == entry.value &&
            entry.value.owners.isNotEmpty) {
          _syncController.add((generation, messages));
        }
      } catch (_) {
        if (_isReady(generation)) {
          debugPrint('ChatService: message sync failed');
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final generation = _generation;
    if (state != AppLifecycleState.resumed || !_isReady(generation)) return;
    unawaited(_syncAll(generation));
    unawaited(
      _runNative(() async {
        if (!_isReady(generation)) return;
        try {
          await _pusher.connect();
        } catch (_) {
          debugPrint('ChatService: Pusher reconnect failed');
        }
      }),
    );
  }

  @override
  Future<void> endSession() => disconnect();

  @override
  void invalidateSession() => unawaited(disconnect());

  /// Disconnect Pusher and drop all subscriptions (e.g. on logout).
  /// The instance can be re-initialized afterwards.
  Future<void> disconnect() {
    _generation++;
    _initialized = false;
    _initFuture = null;
    _authorizationCancellation.cancel();
    _authorizationCancellation = CancelToken();
    _subscriptions.clear();
    _readyChannels.clear();
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    return _disconnectFuture ??= _runNative(() async {
      for (final channel in _nativeChannels.toList()) {
        await _unsubscribeNative(channel);
      }
      _nativeChannels.clear();
      if (!_nativeStarted) return;
      try {
        await _pusher.disconnect();
      } catch (_) {
        debugPrint('ChatService: Pusher disconnect failed');
      } finally {
        _nativeStarted = false;
      }
    }).whenComplete(() => _disconnectFuture = null);
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _messageController.close();
    await _syncController.close();
    await _messageReadController.close();
    await _typingController.close();
  }
}
