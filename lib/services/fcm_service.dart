import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';

class FcmService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  Future<void> initialize() async {
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // Handle foreground messages
      print('FCM Message: ${message.notification?.title}');
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      // Handle message opened from background
      print('FCM Message opened: ${message.data}');
    });
  }

  Future<String?> getFcmToken() async {
    final token = await _messaging.getToken();
    return token;
  }

  Future<void> refreshToken() async {
    // Token auto-refreshes, manual refresh deprecated in latest Firebase SDK
    // Use onTokenRefresh listener if needed
    await _messaging.deleteToken();
    await _messaging.getToken();
  }
}
