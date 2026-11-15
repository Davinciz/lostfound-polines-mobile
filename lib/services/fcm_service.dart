import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../api/api_client.dart';
import '../screens/auth/auth_provider.dart';
import 'notification_router.dart';
import 'unread_badge_notifier.dart';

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
class FcmService implements AuthSessionLifecycle {
  FcmService({
    required this.apiClient,
    required this.auth,
    required this.router,
    this.unreadBadgeNotifier,
    FcmMessagingSource? messaging,
    this.enabled = true,
    this.cleanupTimeout = const Duration(seconds: 5),
  }) : _messaging = messaging ?? FirebaseFcmMessagingSource();

  final ApiClient apiClient;
  final AuthProvider auth;
  final NotificationRouter router;
  final UnreadBadgeNotifier? unreadBadgeNotifier;
  final bool enabled;
  final Duration cleanupTimeout;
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
  bool _sessionStopped = false;
  Future<FcmAuth?>? _sessionAuth;
  CancelToken _putCancellation = CancelToken();
  CancelToken? _cleanupCancellation;
  final Set<String> _attemptedTokens = {};
  String? _knownToken;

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
      !_sessionStopped &&
      !auth.isLoggingOut &&
      session == _session &&
      auth.isAuthenticated &&
      auth.user?.id == _userId;

  void _onAuthChanged() {
    if (_disposed || auth.isLoading || auth.isLoggingOut) return;
    _authSettled = true;
    final userId = auth.user?.id;
    if (userId == null) _initialMessageAllowed = false;
    if (userId == _userId) {
      if (userId == null) _pendingOpen = null;
      return;
    }
    unreadBadgeNotifier?.endSession();
    if (_userId != null) _pendingOpen = null;
    _putCancellation.cancel();
    _cleanupCancellation?.cancel();
    _userId = userId;
    _session++;
    _navigationReady = false;
    router.cancelPending();
    _attemptedTokens.clear();
    _knownToken = null;
    if (userId == null) {
      _sessionStopped = true;
      _pendingOpen = null;
      return;
    }
    unreadBadgeNotifier?.startSession();
    _sessionStopped = false;
    _putCancellation = CancelToken();
    _tokenUpdates = Future<void>.value();
    _sessionAuth = apiClient.captureFcmAuth().catchError((_) => null);
    unawaited(_configureSession(_session));
  }

  Future<void> _configureSession(int session) async {
    final revision = _tokenRevision;
    try {
      await _messaging.requestPermission();
    } catch (_) {
      // Denied/unavailable permissions must not interrupt login.
    }
    if (!_isCurrentSession(session)) return;
    try {
      await _messaging.configureForeground();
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
    _knownToken = token;
    final authorization = _sessionAuth;
    final cancellation = _putCancellation;
    _tokenUpdates = _tokenUpdates.then((_) async {
      if (!_isCurrentSession(session)) return;
      try {
        final snapshot = await authorization;
        if (snapshot == null ||
            !_isCurrentSession(session) ||
            cancellation.isCancelled) {
          return;
        }
        _attemptedTokens.add(token);
        await apiClient.updateFcmToken(
          token,
          auth: snapshot,
          cancelToken: cancellation,
        );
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
    if (_disposed ||
        _sessionStopped ||
        auth.isLoggingOut ||
        (_authSettled && !auth.isAuthenticated)) {
      return;
    }
    final target = notificationTarget(message.data);
    if (target == null) return;
    _pendingOpen = target;
    _flushPendingOpen();
  }

  /// Called after MainTabScreen's first frame, including restored login.
  void authenticatedScreenReady() {
    if (!_initialized ||
        !auth.isAuthenticated ||
        auth.isLoggingOut ||
        _sessionStopped) {
      return;
    }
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
    if (target?.destination == NotificationDestination.chat) {
      unawaited(unreadBadgeNotifier?.refresh() ?? Future<void>.value());
    }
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

  void _suspendSession({required bool cancelUploads}) {
    unreadBadgeNotifier?.endSession();
    _sessionStopped = true;
    _session++;
    _navigationReady = false;
    _initialMessageAllowed = false;
    _pendingOpen = null;
    router.cancelPending();
    if (cancelUploads) _putCancellation.cancel();
  }

  @override
  void invalidateSession() {
    _suspendSession(cancelUploads: true);
    _cleanupCancellation?.cancel();
  }

  @override
  Future<void> endSession() {
    final tokens = {..._attemptedTokens, ?_knownToken};
    final authorization = _sessionAuth;
    final uploads = _tokenUpdates;
    final putCancellation = _putCancellation;
    _suspendSession(cancelUploads: false);
    final cancellation = CancelToken();
    _cleanupCancellation = cancellation;

    return _releaseTokens(
      tokens,
      authorization,
      uploads,
      putCancellation,
      cancellation,
    );
  }

  Future<void> _releaseTokens(
    Set<String> tokens,
    Future<FcmAuth?>? authorization,
    Future<void> uploads,
    CancelToken putCancellation,
    CancelToken cancellation,
  ) async {
    final budget = Stopwatch()..start();
    try {
      if (tokens.isEmpty || authorization == null) return;
      // Confirm the in-flight PUT ended before sending DELETE. Queued PUTs
      // observe the ended session and never start. An unconfirmed PUT means
      // cleanup cannot be considered successful, even after cancellation.
      await _withinBudget(uploads, cancellation, budget);
      final snapshot = await _withinBudget(authorization, cancellation, budget);
      if (snapshot == null) return;
      for (final token in tokens) {
        if (cancellation.isCancelled || budget.elapsed >= cleanupTimeout) {
          return;
        }
        await _withinBudget(
          apiClient.releaseFcmToken(
            token,
            auth: snapshot,
            cancelToken: cancellation,
          ),
          cancellation,
          budget,
        );
      }
    } catch (_) {
      // Offline/expired auth/timeout never prevents local logout. No retries.
    } finally {
      putCancellation.cancel();
      cancellation.cancel();
      budget.stop();
    }
  }

  Future<T> _withinBudget<T>(
    Future<T> work,
    CancelToken cancellation,
    Stopwatch budget,
  ) {
    final remaining = cleanupTimeout - budget.elapsed;
    if (remaining <= Duration.zero || cancellation.isCancelled) {
      throw TimeoutException('FCM cleanup deadline reached');
    }
    return Future.any<T>([
      work,
      cancellation.whenCancel.then<T>((error) => throw error),
    ]).timeout(remaining);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    invalidateSession();
    auth.detachSessionLifecycle(this);
    auth.removeListener(_onAuthChanged);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _pendingOpen = null;
    router.dismissBanner();
  }
}
