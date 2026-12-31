import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/auth_response.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/google_sign_in_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';

Future<void> _flush() => Future<void>.delayed(Duration.zero);
RemoteMessage _chat() => const RemoteMessage(
  data: {'type': 'chat', 'conversation_id': 'chat-a'},
  notification: RemoteNotification(title: 'Judul', body: 'Isi'),
);

void main() {
  late _Api api;
  late AuthProvider auth;
  late _Messaging messaging;
  late _Router router;
  late FcmService service;

  void configure({Duration timeout = const Duration(seconds: 5)}) {
    service = FcmService(
      apiClient: api,
      auth: auth,
      router: router,
      messaging: messaging,
      cleanupTimeout: timeout,
    );
    auth.attachSessionLifecycle(service);
    service.initialize();
  }

  Future<void> loginA({bool ready = true}) async {
    auth.updateUser(User(id: 'A'));
    if (ready) service.authenticatedScreenReady();
    await _flush();
  }

  setUp(() {
    api = _Api();
    auth = AuthProvider(api);
    api.authAvailable = () => auth.isAuthenticated;
    messaging = _Messaging();
    router = _Router(api, auth);
  });
  tearDown(() async {
    service.dispose();
    await messaging.close();
    auth.dispose();
  });

  test(
    'normal logout releases the registered token before clearing local auth',
    () async {
      configure();
      await loginA();
      final originalAuth = api.snapshot;

      await auth.logout();

      expect(api.events, ['put:initial', 'delete:initial', 'local']);
      expect(api.deleteHadAuth, [true]);
      expect(api.deleteAuth.single, same(originalAuth));
      expect(api.serverToken, isNull);
      expect(api.localClears, 1);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.isLoggingOut, isFalse);
      expect(service.cleanupTimeout, const Duration(seconds: 5));
    },
  );

  for (final status in [null, 401, 403, 404, 500]) {
    test(
      'DELETE failure $status still finishes local logout without retry',
      () async {
        configure();
        await loginA();
        final request = RequestOptions(path: '/users/me/fcm-token');
        api.deleteError = DioException(
          requestOptions: request,
          response: status == null
              ? null
              : Response(requestOptions: request, statusCode: status),
        );

        await auth.logout();

        expect(api.deletedTokens, ['initial']);
        expect(api.localClears, 1);
        expect(auth.isAuthenticated, isFalse);
        messaging.refreshes.add('after-logout');
        await _flush();
        expect(api.putTokens, ['initial']);
      },
    );
  }

  test(
    'timeout cancels DELETE and old completion cannot clear account B',
    () async {
      configure(timeout: const Duration(milliseconds: 35));
      await loginA();
      api.pendingDelete = Completer<void>();

      await auth.logout();

      expect(api.deleteCancellation!.isCancelled, isTrue);
      expect(api.localClears, 1);
      expect(auth.isAuthenticated, isFalse);
      await auth.googleLogin('B');
      service.authenticatedScreenReady();
      await _flush();
      api.pendingDelete!.complete();
      await _flush();
      expect(auth.user?.id, 'B');
      expect(api.localClears, 1);
      expect(api.deleteAuth.single, isNot(same(api.snapshot)));
      expect(api.putTokens, ['initial', 'initial']);
    },
  );

  test(
    'failing Google sign-out uses the same release and local cleanup',
    () async {
      configure();
      await loginA();
      final google = _Google();

      await auth.logoutWithGoogle(google);

      expect(google.calls, 1);
      expect(api.events, ['put:initial', 'delete:initial', 'local']);
      expect(auth.isAuthenticated, isFalse);
    },
  );

  test('concurrent logout calls share one cleanup', () async {
    configure();
    await loginA();
    api.pendingDelete = Completer<void>();
    final first = auth.logout();
    final second = auth.logoutWithGoogle(_Google());
    expect(identical(first, second), isTrue);
    await _flush();
    expect(api.deletedTokens, ['initial']);
    api.pendingDelete!.complete();

    await Future.wait([first, second]);

    expect(api.deletedTokens.length, 1);
    expect(api.localClears, 1);
  });

  test(
    'queued refresh is skipped; completed in-flight PUT precedes all DELETEs',
    () async {
      configure();
      api.pendingPut = Completer<void>();
      await loginA();
      messaging.refreshes.add('new');
      await _flush();
      final logout = auth.logout();
      messaging.refreshes.add('too-late');
      await _flush();
      expect(api.deletedTokens, isEmpty);
      expect(api.putTokens, ['initial']);
      api.pendingPut!.complete();

      await logout;

      expect(api.events, [
        'put:initial',
        'delete:initial',
        'delete:new',
        'local',
      ]);
      expect(api.serverToken, isNull);
      expect(api.putCancellation!.isCancelled, isTrue);
    },
  );

  test(
    'old registered token and refreshed in-flight token are both released',
    () async {
      configure();
      await loginA();
      api.pendingPut = Completer<void>();
      messaging.refreshes.add('new');
      await _flush();
      final logout = auth.logout();
      await _flush();
      expect(api.deletedTokens, isEmpty);
      api.pendingPut!.complete();
      await logout;
      expect(api.putTokens, ['initial', 'new']);
      expect(api.deletedTokens, ['initial', 'new']);
      expect(api.serverToken, isNull);
    },
  );

  test('unconfirmed PUT times out without claiming a successful DELETE or blocking B', () async {
    configure(timeout: const Duration(milliseconds: 35));
    api.pendingPut = Completer<void>();
    await loginA();
    final oldPutAuth = api.putAuth.single;
    await auth.logout();
    expect(api.deletedTokens, isEmpty);
    expect(api.putCancellation!.isCancelled, isTrue);
    final oldPut = api.pendingPut!;
    api.pendingPut = null;
    await auth.googleLogin('B');
    service.authenticatedScreenReady();
    await _flush();
    oldPut.complete();
    await _flush();
    expect(auth.user?.id, 'B');
    expect(api.localClears, 1);
    expect(api.putAuth.last, isNot(same(oldPutAuth)));
    expect(api.putTokens, ['initial', 'initial']);
  });

  test(
    'late getToken, refresh and cold message from ended session are ignored',
    () async {
      configure();
      messaging.pendingToken = Completer<String?>();
      await loginA();
      await auth.logout();
      messaging.pendingToken!.complete('late');
      messaging.initial.complete(_chat());
      messaging.refreshes.add('late-refresh');
      await _flush();
      expect(api.putTokens, isEmpty);
      expect(api.deletedTokens, isEmpty);
      expect(router.opened, 0);
      expect(auth.isAuthenticated, isFalse);
    },
  );

  test(
    'pending open and live banner are invalidated before DELETE completes',
    () async {
      configure();
      await loginA();
      messaging.foreground.add(_chat());
      await _flush();
      expect(router.banner, isTrue);
      final oldGuard = router.guard!;
      api.pendingDelete = Completer<void>();
      final logout = auth.logout();
      expect(router.banner, isFalse);
      expect(oldGuard(), isFalse);
      expect(auth.isAuthenticated, isTrue);
      messaging.opened.add(_chat());
      messaging.foreground.add(_chat());
      service.authenticatedScreenReady();
      await _flush();
      expect(router.opened, 0);
      expect(router.banner, isFalse);
      api.pendingDelete!.complete();
      await logout;
    },
  );

  test('queued cold/opened navigation is dropped when logout starts', () async {
    configure();
    await loginA(ready: false);
    messaging.opened.add(_chat());
    await _flush();
    await auth.logout();
    await auth.googleLogin('B');
    service.authenticatedScreenReady();
    await _flush();
    expect(router.opened, 0);
  });

  test(
    'no known token and no authenticated session still logout locally',
    () async {
      configure();
      api.snapshot = null;
      await auth.logout();
      expect(api.deletedTokens, isEmpty);
      expect(api.localClears, 1);
      expect(auth.isAuthenticated, isFalse);
    },
  );

  test(
    'authenticated session without a known device token skips DELETE',
    () async {
      configure();
      messaging.token = null;
      await loginA();
      await auth.logout();
      expect(api.putTokens, isEmpty);
      expect(api.deletedTokens, isEmpty);
      expect(api.localClears, 1);
    },
  );

  test(
    'missing bearer snapshot never falls back to another sessions credentials',
    () async {
      configure();
      api.snapshot = null;
      await loginA();
      await auth.logout();
      expect(api.putTokens, isEmpty);
      expect(api.deletedTokens, isEmpty);
      expect(auth.isAuthenticated, isFalse);
    },
  );

  test(
    'forceLogout disables FCM and clears local auth without a DELETE loop',
    () async {
      configure();
      await loginA();
      auth.forceLogout();
      messaging.refreshes.add('ignored');
      messaging.opened.add(_chat());
      await _flush();
      expect(auth.isAuthenticated, isFalse);
      expect(api.localClears, 1);
      expect(api.deletedTokens, isEmpty);
      expect(api.putTokens, ['initial']);
      expect(router.opened, 0);
    },
  );

  test('login waits for prior cleanup and login/logout/login keeps single listeners', () async {
    configure();
    service.initialize();
    await loginA();
    api.pendingDelete = Completer<void>();
    final logout = auth.logout();
    final login = auth.googleLogin('B');
    await _flush();
    expect(api.loginCalls, 0);
    api.pendingDelete!.complete();
    await logout;
    await login;
    service.authenticatedScreenReady();
    messaging.refreshes.add('B-refresh');
    messaging.opened.add(_chat());
    await _flush();
    expect(auth.user?.id, 'B');
    expect(api.localClears, 1);
    expect(messaging.permissionCalls, 2);
    expect(messaging.listenCalls, 3);
    expect(api.putTokens.last, 'B-refresh');
    expect(router.opened, 1);
  });
}

class _Api extends ApiClient {
  FcmAuth? snapshot = FcmAuth('dummy-auth-A');
  bool Function() authAvailable = () => true;
  final events = <String>[];
  final putTokens = <String>[];
  final deletedTokens = <String>[];
  final putAuth = <FcmAuth?>[];
  final deleteAuth = <FcmAuth>[];
  final deleteHadAuth = <bool>[];
  String? serverToken;
  Object? deleteError;
  Completer<void>? pendingPut;
  Completer<void>? pendingDelete;
  CancelToken? putCancellation;
  CancelToken? deleteCancellation;
  int localClears = 0;
  int loginCalls = 0;

  @override
  Future<FcmAuth?> captureFcmAuth() async => snapshot;
  @override
  Future<void> updateFcmToken(
    String token, {
    FcmAuth? auth,
    CancelToken? cancelToken,
  }) async {
    events.add('put:$token');
    putTokens.add(token);
    putAuth.add(auth);
    putCancellation = cancelToken;
    final pending = pendingPut;
    if (pending != null) await pending.future;
    serverToken = token;
  }

  @override
  Future<void> releaseFcmToken(
    String token, {
    required FcmAuth auth,
    required CancelToken cancelToken,
  }) async {
    events.add('delete:$token');
    deletedTokens.add(token);
    deleteAuth.add(auth);
    deleteHadAuth.add(authAvailable());
    deleteCancellation = cancelToken;
    if (deleteError != null) throw deleteError!;
    final pending = pendingDelete;
    if (pending != null) await pending.future;
    if (!cancelToken.isCancelled && serverToken == token) serverToken = null;
  }

  @override
  Future<void> logout() async {
    events.add('local');
    localClears++;
    snapshot = null;
  }

  @override
  Future<AuthResponse> googleLogin(
    String idToken, {
    void Function(User)? beforeSavingSession,
  }) async {
    loginCalls++;
    final user = User(id: idToken);
    beforeSavingSession?.call(user);
    snapshot = FcmAuth('dummy-auth-$idToken');
    return AuthResponse(user: user, token: 'dummy-auth');
  }
}

class _Messaging implements FcmMessagingSource {
  int permissionCalls = 0;
  int listenCalls = 0;
  final initial = Completer<RemoteMessage?>();
  Completer<String?>? pendingToken;
  String? token = 'initial';
  late final foreground = StreamController<RemoteMessage>.broadcast(
    onListen: () => listenCalls++,
  );
  late final opened = StreamController<RemoteMessage>.broadcast(
    onListen: () => listenCalls++,
  );
  late final refreshes = StreamController<String>.broadcast(
    onListen: () => listenCalls++,
  );
  @override
  Stream<RemoteMessage> get foregroundMessages => foreground.stream;
  @override
  Stream<RemoteMessage> get openedMessages => opened.stream;
  @override
  Stream<String> get tokenRefreshes => refreshes.stream;
  @override
  Future<RemoteMessage?> getInitialMessage() => initial.future;
  @override
  Future<String?> getToken() async => pendingToken?.future ?? token;
  @override
  Future<void> configureForeground() async {}
  @override
  Future<void> requestPermission() async {
    permissionCalls++;
  }

  Future<void> close() async {
    await foreground.close();
    await opened.close();
    await refreshes.close();
  }
}

class _Router extends NotificationRouter {
  _Router(ApiClient api, AuthProvider auth)
    : super(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      );
  int opened = 0;
  bool banner = false;
  bool Function()? guard;
  @override
  Future<void> open(
    NotificationTarget target, {
    required bool Function() isCurrentSession,
  }) async {
    if (isCurrentSession()) opened++;
  }

  @override
  void showForeground({
    required NotificationTarget target,
    required String title,
    required String body,
    required bool Function() isCurrentSession,
  }) {
    if (isCurrentSession()) banner = true;
    guard = isCurrentSession;
  }

  @override
  void dismissBanner() {
    banner = false;
  }
}

class _Google extends GoogleSignInService {
  _Google() : super('dummy-google-client');
  int calls = 0;
  @override
  Future<void> signOut() async {
    calls++;
    throw Exception('Sign-out unavailable');
  }
}
