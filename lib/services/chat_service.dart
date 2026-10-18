import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';
import '../api/api_client.dart';
import '../models/chat_message.dart';

class ChatService with WidgetsBindingObserver {
  final ApiClient _apiClient;
  final PusherChannelsFlutter _pusher = PusherChannelsFlutter.getInstance();

  final _messageController = StreamController<ChatMessage>.broadcast();
  Stream<ChatMessage> get messageStream => _messageController.stream;

  final Map<String, dynamic> _subscriptions = {};
  bool _initialized = false;
  String? _currentConversationId;

  ChatService(this._apiClient);

  Future<void> initialize({
    required String pusherKey,
    required String pusherCluster,
  }) async {
    if (_initialized) return;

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

      WidgetsBinding.instance.addObserver(this);
    } catch (e) {
      debugPrint('ChatService init error: $e');
      rethrow;
    }
  }

  dynamic _onAuthorizer(String channelName, String socketId, dynamic options) async {
    try {
      final response = await _apiClient.dio.post(
        '${ApiClient.baseUrl}/broadcasting/auth',
        data: {
          'socket_id': socketId,
          'channel_name': channelName,
        },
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
      // Reconnected, sync messages
      if (_currentConversationId != null) {
        _syncMessages(_currentConversationId!);
      }
    }
  }

  void _onError(String message, int? code, dynamic e) {
    debugPrint('Pusher error: $message (code: $code)');
  }

  void _onEvent(PusherEvent event) {
    if (event.eventName == 'MessageSent') {
      try {
        final data = jsonDecode(event.data);
        final message = ChatMessage.fromJson(data);
        _messageController.add(message);
      } catch (e) {
        debugPrint('Parse MessageSent error: $e');
      }
    }
  }

  Future<void> subscribe(String conversationId) async {
    if (!_initialized) return;

    _currentConversationId = conversationId;
    final channelName = 'private-conversation.$conversationId';

    if (_subscriptions.containsKey(channelName)) return;

    try {
      await _pusher.subscribe(channelName: channelName);
      _subscriptions[channelName] = true;
      debugPrint('Subscribed to $channelName');
    } catch (e) {
      debugPrint('Subscribe error: $e');
    }
  }

  Future<void> unsubscribe(String conversationId) async {
    final channelName = 'private-conversation.$conversationId';

    if (!_subscriptions.containsKey(channelName)) return;

    try {
      await _pusher.unsubscribe(channelName: channelName);
      _subscriptions.remove(channelName);
      
      if (_currentConversationId == conversationId) {
        _currentConversationId = null;
      }
      
      debugPrint('Unsubscribed from $channelName');
    } catch (e) {
      debugPrint('Unsubscribe error: $e');
    }
  }

  Future<void> _syncMessages(String conversationId) async {
    try {
      // Fetch latest messages untuk menghindari pesan terlewat
      await _apiClient.getMessages(conversationId, limit: 10);
    } catch (e) {
      debugPrint('Sync messages error: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App kembali foreground, sync messages
      if (_currentConversationId != null) {
        _syncMessages(_currentConversationId!);
      }
      
      // Reconnect jika terputus
      _pusher.connect();
    }
  }

  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);
    
    for (final channelName in _subscriptions.keys.toList()) {
      try {
        await _pusher.unsubscribe(channelName: channelName);
      } catch (_) {}
    }
    
    await _pusher.disconnect();
    await _messageController.close();
    _initialized = false;
  }
}
