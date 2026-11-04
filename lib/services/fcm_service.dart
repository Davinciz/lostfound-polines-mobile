import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../api/api_client.dart';
import '../screens/auth/auth_provider.dart';
import 'notification_router.dart';

abstract interface class FcmMessagingSource {
  Stream<RemoteMessage> get foregroundMessages;
  Stream<RemoteMessage> get openedMessages;
  Stream<String> get tokenRefreshes;
  Future<void> requestPermission();
  Future<void> configureForeground();
  Future<String?> getToken();
  Future<RemoteMessage?> getInitialMessage();
}

class FirebaseFcmMessagingSource implements FcmMessagingSource {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;
  @override
  Stream<RemoteMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp;
  @override
  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;
  @override
  Future<void> requestPermission() async {
    await _messaging.requestPermission();
  }

  @override
  Future<void> configureForeground() =>
      _messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
  @override
  Future<String?> getToken() => _messaging.getToken();
  @override
  Future<RemoteMessage?> getInitialMessage() => _messaging.getInitialMessage();
}

/// One app-scoped instance owns listeners; auth changes only start/end sessions.
class FcmService {
  FcmService({
    required this.apiClient,
    required this.auth,
    required this.router,
    FcmMessagingSource? messaging,
    this.enabled = true,
  }) : _messaging = messaging ?? FirebaseFcmMessagingSource();

  final ApiClient apiClient;
  final AuthProvider auth;
  final NotificationRouter router;
  final bool enabled;
  final FcmMessagingSource _messaging;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void> _tokenUpdates = Future<void>.value();
  bool _initialized = false;
  bool _disposed = false;
  bool _authSettled = false;
  bool _navigationReady = false;
  bool _initialMessageAllowed = true;
  String? _userId;
  int _session = 0;
  int _tokenRevision = 0;
  NotificationTarget? _pendingOpen;

  void initialize() {
    if (_initialized || _disposed || !enabled) return;
    _initialized = true;
    auth.addListener(_onAuthChanged);
    _subscriptions.addAll([
      _messaging.foregroundMessages.listen(_onForeground, onError: (_) {}),
      _messaging.openedMessages.listen(_onOpened, onError: (_) {}),
      _messaging.tokenRefreshes.listen((token) {
        _tokenRevision++;
        _syncToken(token, _session);
      }, onError: (_) {}),
    ]);
    unawaited(_readInitialMessage());
    if (auth.isAuthenticated) _onAuthChanged();
  }

  bool _isCurrentSession(int session) =>
      !_disposed &&
      session == _session &&
      auth.isAuthenticated &&
      auth.user?.id == _userId;

  void _onAuthChanged() {
    if (_disposed || auth.isLoading) return;
    _authSettled = true;
    final userId = auth.user?.id;
    if (userId == null) _initialMessageAllowed = false;
    if (userId == _userId) {
      if (userId == null) _pendingOpen = null;
      return;
    }
    if (_userId != null) _pendingOpen = null;
    _userId = userId;
    _session++;
    _navigationReady = false;
    router.dismissBanner();
    if (userId == null) {
      _pendingOpen = null;
      return;
    }
    unawaited(_configureSession(_session));
  }

  Future<void> _configureSession(int session) async {
    try {
      await _messaging.requestPermission();
    } catch (_) {
      // Denied/unavailable permissions must not interrupt login.
    }
    if (!_isCurrentSession(session)) return;
    try {
      await _messaging.configureForeground();
      final revision = _tokenRevision;
      final token = await _messaging.getToken();
      if (revision == _tokenRevision && token != null) {
        _syncToken(token, session);
      }
    } catch (_) {
      // Messaging may be unavailable on devices without Google Play services.
    }
  }

  void _syncToken(String token, int session) {
    if (token.isEmpty || !_isCurrentSession(session)) return;
    _tokenUpdates = _tokenUpdates.then((_) async {
      if (!_isCurrentSession(session)) return;
      try {
        await apiClient.updateFcmToken(token);
      } catch (_) {
        // Never print tokens or request errors containing token payloads.
      }
    });
  }

  Future<void> _readInitialMessage() async {
    try {
      final message = await _messaging.getInitialMessage();
      if (!_disposed && _initialMessageAllowed && message != null) {
        _onOpened(message);
      }
    } catch (_) {
      // A normal launch need not have an initial notification.
    }
  }

  void _onOpened(RemoteMessage message) {
    if (_disposed || (_authSettled && !auth.isAuthenticated)) return;
    final target = notificationTarget(message.data);
    if (target == null) return;
    _pendingOpen = target;
    _flushPendingOpen();
  }

  /// Called after MainTabScreen's first frame, including restored login.
  void authenticatedScreenReady() {
    if (!_initialized || !auth.isAuthenticated) return;
    _onAuthChanged();
    _navigationReady = true;
    _flushPendingOpen();
  }

  void _flushPendingOpen() {
    if (!_navigationReady || !_isCurrentSession(_session)) return;
    final target = _pendingOpen;
    _pendingOpen = null;
    if (target == null) return;
    final session = _session;
    unawaited(
      router.open(target, isCurrentSession: () => _isCurrentSession(session)),
    );
  }

  void _onForeground(RemoteMessage message) {
    if (!_navigationReady || !_isCurrentSession(_session)) return;
    final target = notificationTarget(message.data);
    if (!shouldShowNotificationBanner(
      target,
      activeConversationId: activeChatTracker.conversationId,
    )) {
      return;
    }
    final session = _session;
    router.showForeground(
      target: target!,
      title: message.notification?.title ?? 'Lost & Found',
      body: message.notification?.body ?? '',
      isCurrentSession: () => _isCurrentSession(session),
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    auth.removeListener(_onAuthChanged);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _pendingOpen = null;
    router.dismissBanner();
  }
}
