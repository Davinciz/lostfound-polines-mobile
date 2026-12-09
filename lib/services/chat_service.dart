import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

import '../api/api_client.dart';
import '../models/chat_message.dart';
import '../models/message_read_event.dart';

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
class ChatService with WidgetsBindingObserver {
  ChatService(
    this._apiClient, {
    this._pusherKey = const String.fromEnvironment('PUSHER_APP_KEY'),
    this._pusherCluster = const String.fromEnvironment('PUSHER_CLUSTER'),
  });

  final ApiClient _apiClient;
  final String _pusherKey;
  final String _pusherCluster;
  final PusherChannelsFlutter _pusher = PusherChannelsFlutter.getInstance();

  final _messageController = StreamController<ChatMessage>.broadcast();
  final _syncController = StreamController<List<ChatMessage>>.broadcast();
  final _messageReadController = StreamController<MessageReadEvent>.broadcast();
  final _typingController = StreamController<ChatTypingEvent>.broadcast();

  /// Realtime messages pushed by Pusher (event `MessageSent`).
  Stream<ChatMessage> get messageStream => _messageController.stream;

  /// Batches fetched to fill gaps after reconnect/resume. Consumers merge
  /// them into their store (dedup by id) without scroll/read side effects.
  Stream<List<ChatMessage>> get syncStream => _syncController.stream;

  /// Read receipts broadcast by Pusher (event `MessageRead`).
  Stream<MessageReadEvent> get messageReadStream =>
      _messageReadController.stream;

  static const String _newMessageEvent = 'MessageSent';
  static const String _messageReadEvent = 'MessageRead';

  Stream<ChatTypingEvent> get typingStream => _typingController.stream;

  static const String _typingEvent = 'client-typing';
  static const String _channelPrefix = 'private-conversation.';

  final _subscriptions = <String, _ChatSubscription>{};
  // The plugin may return from subscribe before Pusher authorizes the channel.
  final Set<String> _readyChannels = {};
  bool _initialized = false;
  bool _observing = false;
  Future<void>? _initFuture;

  /// Initialize Pusher a single time for the app session. Idempotent.
  Future<void> ensureInitialized() {
    if (_initialized) return Future<void>.value();
    return _initFuture ??= _initialize().whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _initialize() async {
    if (_pusherKey.isEmpty || _pusherCluster.isEmpty) {
      debugPrint('ChatService: Pusher credentials not provided');
      return;
    }

    try {
      await _pusher.init(
        apiKey: _pusherKey,
        cluster: _pusherCluster,
        onConnectionStateChange: _onConnectionStateChange,
        onError: _onError,
        onEvent: _onEvent,
        onAuthorizer: _onAuthorizer,
        onSubscriptionSucceeded: (channelName, _) {
          if (channelName.startsWith(_channelPrefix) &&
              _subscriptions.containsKey(
                channelName.substring(_channelPrefix.length),
              )) {
            _readyChannels.add(channelName);
          }
        },
      );
      await _pusher.connect();
      _initialized = true;
      if (!_observing) {
        WidgetsBinding.instance.addObserver(this);
        _observing = true;
      }
    } catch (e) {
      debugPrint('ChatService init error: $e');
    }
  }

  Future<void> subscribe(String conversationId, {required Object owner}) {
    final existing = _subscriptions[conversationId];
    if (existing != null) {
      existing.owners.add(owner);
      return existing.ready;
    }
    final subscription = _ChatSubscription()..owners.add(owner);
    _subscriptions[conversationId] = subscription;
    return subscription.ready = _subscribeChannel(conversationId, subscription);
  }

  Future<void> _subscribeChannel(
    String conversationId,
    _ChatSubscription subscription,
  ) async {
    try {
      await ensureInitialized();
      if (_subscriptions[conversationId] != subscription) return;
      if (_initialized && subscription.owners.isNotEmpty) {
        await _pusher.subscribe(channelName: '$_channelPrefix$conversationId');
        return;
      }
    } catch (e) {
      debugPrint('Subscribe error: $e');
    }
    if (_subscriptions[conversationId] == subscription) {
      _subscriptions.remove(conversationId);
      _readyChannels.remove('$_channelPrefix$conversationId');
    }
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
    if (!_initialized) return;

    try {
      await _pusher.unsubscribe(channelName: channelName);
    } catch (e) {
      debugPrint('Unsubscribe error: $e');
    }
  }

  Future<void> sendTyping(
    String conversationId, {
    required Object owner,
    required String userId,
    required bool isTyping,
  }) async {
    final channelName = '$_channelPrefix$conversationId';
    if (!_initialized ||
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

  dynamic _onAuthorizer(
    String channelName,
    String socketId,
    dynamic options,
  ) async {
    try {
      final response = await _apiClient.dio.post(
        '${ApiClient.baseUrl}/broadcasting/auth',
        data: {'socket_id': socketId, 'channel_name': channelName},
      );
      return response.data;
    } catch (e) {
      debugPrint('Pusher auth error: $e');
      rethrow;
    }
  }

  void _onConnectionStateChange(String currentState, String? previousState) {
    debugPrint('Pusher state: $previousState -> $currentState');
    if (currentState != 'CONNECTED') _readyChannels.clear();
    if (currentState == 'CONNECTED' && previousState != null) {
      _syncAll();
    }
  }

  void _onError(String message, int? code, dynamic e) {
    debugPrint('Pusher error: $message (code: $code)');
  }

  void _onEvent(PusherEvent event) {
    if (event.eventName == _typingEvent) {
      _handleTypingEvent(event);
      return;
    }
    if (event.eventName != _newMessageEvent &&
        event.eventName != _messageReadEvent) {
      return;
    }
    try {
      final data = jsonDecode(event.data) as Map<String, dynamic>;
      if (event.eventName == _newMessageEvent) {
        _messageController.add(ChatMessage.fromJson(data));
      } else {
        _messageReadController.add(MessageReadEvent.fromJson(data));
      }
    } catch (e) {
      debugPrint('Parse ${event.eventName} error: $e');
    }
  }

  void _handleTypingEvent(PusherEvent event) {
    if (!event.channelName.startsWith(_channelPrefix)) return;
    final conversationId = event.channelName.substring(_channelPrefix.length);
    if (_subscriptions[conversationId]?.owners.isNotEmpty != true) return;

    try {
      final data = event.data is String ? jsonDecode(event.data) : event.data;
      if (data is! Map) return;
      final userId = data['user_id'];
      final isTyping = data['is_typing'];
      if (userId is! String || userId.isEmpty || isTyping is! bool) return;
      _typingController.add((
        conversationId: conversationId,
        userId: userId,
        isTyping: isTyping,
      ));
    } catch (_) {
      // Ignore malformed client events.
    }
  }

  /// Fetch the latest messages for every subscribed conversation and emit
  /// them on [syncStream] so the open screen can fill gaps.
  Future<void> _syncAll() async {
    for (final id in _subscriptions.keys.toList()) {
      try {
        final messages = await _apiClient.getMessages(id, limit: 30);
        if (messages.isNotEmpty) _syncController.add(messages);
      } catch (e) {
        debugPrint('Sync messages error: $e');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAll();
      if (_initialized) _pusher.connect();
    }
  }

  /// Disconnect Pusher and drop all subscriptions (e.g. on logout).
  /// The instance can be re-initialized afterwards.
  Future<void> disconnect() async {
    _subscriptions.clear();
    _readyChannels.clear();
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    if (!_initialized) return;
    try {
      await _pusher.disconnect();
    } catch (e) {
      debugPrint('Pusher disconnect error: $e');
    }
    _initialized = false;
  }

  Future<void> dispose() async {
    await disconnect();
    await _messageController.close();
    await _syncController.close();
    await _messageReadController.close();
    await _typingController.close();
  }
}
