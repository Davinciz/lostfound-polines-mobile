import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

import '../api/api_client.dart';
import '../models/chat_message.dart';
import '../models/message_read_event.dart';

/// Application-level Pusher client.
///
/// One instance lives for the whole session (provided via Provider). It is
/// initialized once after login and torn down on logout. Screens only
/// subscribe/unsubscribe their own conversation channel.
class ChatService with WidgetsBindingObserver {
  ChatService(this._apiClient);

  final ApiClient _apiClient;
  final PusherChannelsFlutter _pusher = PusherChannelsFlutter.getInstance();

  final _messageController = StreamController<ChatMessage>.broadcast();
  final _syncController = StreamController<List<ChatMessage>>.broadcast();
  final _messageReadController = StreamController<MessageReadEvent>.broadcast();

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

  final Set<String> _subscribedIds = {};
  bool _initialized = false;
  bool _observing = false;

  /// Initialize Pusher a single time for the app session. Idempotent.
  Future<void> ensureInitialized() async {
    if (_initialized) return;

    const pusherKey = String.fromEnvironment('PUSHER_APP_KEY');
    const pusherCluster = String.fromEnvironment('PUSHER_CLUSTER');
    if (pusherKey.isEmpty || pusherCluster.isEmpty) {
      debugPrint('ChatService: Pusher credentials not provided');
      return;
    }

    try {
      await _pusher.init(
        apiKey: pusherKey,
        cluster: pusherCluster,
        onConnectionStateChange: _onConnectionStateChange,
        onError: _onError,
        onEvent: _onEvent,
        onAuthorizer: _onAuthorizer,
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

  Future<void> subscribe(String conversationId) async {
    if (_subscribedIds.contains(conversationId)) return;
    _subscribedIds.add(conversationId);

    if (!_initialized) return;

    try {
      await _pusher.subscribe(
        channelName: 'private-conversation.$conversationId',
      );
    } catch (e) {
      debugPrint('Subscribe error: $e');
    }
  }

  Future<void> unsubscribe(String conversationId) async {
    if (!_subscribedIds.remove(conversationId)) return;

    if (!_initialized) return;

    try {
      await _pusher.unsubscribe(
        channelName: 'private-conversation.$conversationId',
      );
    } catch (e) {
      debugPrint('Unsubscribe error: $e');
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
    if (currentState == 'CONNECTED' && previousState != null) {
      _syncAll();
    }
  }

  void _onError(String message, int? code, dynamic e) {
    debugPrint('Pusher error: $message (code: $code)');
  }

  void _onEvent(PusherEvent event) {
    try {
      final data = jsonDecode(event.data) as Map<String, dynamic>;
      if (event.eventName == _newMessageEvent) {
        _messageController.add(ChatMessage.fromJson(data));
      } else if (event.eventName == _messageReadEvent) {
        _messageReadController.add(MessageReadEvent.fromJson(data));
      }
    } catch (e) {
      debugPrint('Parse ${event.eventName} error: $e');
    }
  }

  /// Fetch the latest messages for every subscribed conversation and emit
  /// them on [syncStream] so the open screen can fill gaps.
  Future<void> _syncAll() async {
    for (final id in _subscribedIds.toList()) {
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
    _subscribedIds.clear();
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
  }
}
