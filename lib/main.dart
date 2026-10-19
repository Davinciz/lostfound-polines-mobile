import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'api/api_client.dart';
import 'screens/auth/auth_provider.dart';
import 'screens/auth/auth_wrapper.dart';
import 'services/chat_service.dart';
import 'utils/app_theme.dart';

// Top-level function untuk background FCM handler
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Background FCM: ${message.notification?.title}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize locale data untuk DateFormat Indonesia
  await initializeDateFormatting('id_ID');

  // Initialize Firebase only on mobile platforms
  if (Platform.isAndroid || Platform.isIOS) {
    await Firebase.initializeApp();
    // Setup background handler HARUS sebelum runApp
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  final apiClient = ApiClient();
  runApp(CampusLostFoundApp(apiClient: apiClient));
}

class CampusLostFoundApp extends StatelessWidget {
  final ApiClient apiClient;
  
  const CampusLostFoundApp({super.key, required this.apiClient});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(apiClient),
        ),
        Provider<ChatService>(
          create: (_) => ChatService(apiClient),
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: MaterialApp(
        title: 'Campus Lost & Found',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthWrapper(),
      ),
    );
  }
}
