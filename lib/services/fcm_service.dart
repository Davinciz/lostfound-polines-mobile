import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

class FcmService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  Function(String conversationId)? onChatNotification;

  Future<void> initialize() async {
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('FCM Message: ${message.notification?.title}');
      _handleMessage(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('FCM Message opened: ${message.data}');
      _handleMessage(message);
    });
  }

  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    
    if (data['type'] == 'chat' && data['conversation_id'] != null) {
      final conversationId = data['conversation_id'] as String;
      onChatNotification?.call(conversationId);
    }
  }

  Future<String?> getFcmToken() async {
    final token = await _messaging.getToken();
    return token;
  }

  Future<void> refreshToken() async {
    await _messaging.deleteToken();
    await _messaging.getToken();
  }
}
