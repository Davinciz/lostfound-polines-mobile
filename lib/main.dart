import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'api/api_client.dart';
import 'screens/auth/auth_provider.dart';
import 'screens/auth/auth_screen.dart';
import 'services/chat_service.dart';
import 'services/fcm_service.dart';
import 'services/notification_router.dart';
import 'services/theme_controller.dart';
import 'services/unread_badge_notifier.dart';
import 'utils/app_theme.dart';
import 'screens/auth/intro_screen.dart';
import 'screens/home/main_tab_screen.dart';

/// Global navigator key — dipakai AuthInterceptor untuk navigasi tanpa context.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

UnreadBadgeNotifier createUnreadBadgeNotifier(
  ApiClient apiClient,
  AuthProvider authProvider,
) => UnreadBadgeNotifier(
  loadConversations: () => apiClient.getConversations(archived: false),
  isSessionActive: () =>
      authProvider.isAuthenticated && !authProvider.isLoggingOut,
);

// Top-level function untuk background FCM handler
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Dipanggil AuthInterceptor saat token expired (401 non-login).
/// Hapus user di AuthProvider, navigasi ke AuthScreen, tampilkan pesan.
void _handleSessionExpired() {
  final context = navigatorKey.currentContext;
  if (context == null) return;

  // Reset AuthProvider state
  try {
    context.read<AuthProvider>().forceLogout(storageCleared: true);
  } catch (_) {}

  // Navigasi ke AuthScreen, hapus seluruh stack
  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const AuthScreen()),
    (_) => false,
  );

  // Tampilkan pesan
  ScaffoldMessenger.of(navigatorKey.currentContext!).showSnackBar(
    const SnackBar(
      content: Text('Sesi berakhir, silakan login lagi'),
      duration: Duration(seconds: 3),
    ),
  );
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

  final apiClient = ApiClient(onSessionExpired: _handleSessionExpired);
  final themeMode = await ThemeController.loadMode();
  runApp(CampusLostFoundApp(apiClient: apiClient, initialThemeMode: themeMode));
}

class CampusLostFoundApp extends StatelessWidget {
  final ApiClient apiClient;
  final ThemeMode initialThemeMode;

  const CampusLostFoundApp({
    super.key,
    required this.apiClient,
    this.initialThemeMode = ThemeMode.system,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeController(initialThemeMode),
        ),
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(apiClient),
        ),
        ChangeNotifierProvider<UnreadBadgeNotifier>(
          create: (context) => createUnreadBadgeNotifier(
            apiClient,
            context.read<AuthProvider>(),
          ),
        ),
        Provider<ChatService>(
          create: (context) {
            final auth = context.read<AuthProvider>();
            final chat = ChatService(
              apiClient,
              isSessionActive: () => auth.isAuthenticated && !auth.isLoggingOut,
            );
            auth.attachSessionLifecycle(chat);
            return chat;
          },
          dispose: (_, service) => service.dispose(),
        ),
        Provider<FcmService>(
          lazy: false,
          create: (context) {
            final auth = context.read<AuthProvider>();
            final fcmService = FcmService(
              apiClient: apiClient,
              auth: auth,
              unreadBadgeNotifier: context.read<UnreadBadgeNotifier>(),
              router: NotificationRouter(
                navigatorKey: navigatorKey,
                apiClient: apiClient,
                auth: auth,
              ),
              enabled: Platform.isAndroid || Platform.isIOS,
            );
            auth.attachSessionLifecycle(fcmService);
            return fcmService..initialize();
          },
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, child) => MaterialApp(
          title: 'Lost&Found',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          navigatorObservers: [notificationRouteObserver, mainTabRouteObserver],
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: theme.mode,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).appBarTheme.systemOverlayStyle!,
            child: child!,
          ),
          home: child,
        ),
        child: const IntroScreen(),
      ),
    );
  }
}
