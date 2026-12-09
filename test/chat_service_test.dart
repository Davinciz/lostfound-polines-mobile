import 'dart:async';
import 'dart:convert';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

import 'support/fake_http_client_adapter.dart';

const _channel = 'private-conversation.chat';
const _transport = MethodChannel('pusher_channels_flutter');

Map<String, Object> _message(String id) => {
  'id': id,
  'conversation_id': 'chat',
  'sender_id': 'other',
  'message': 'Pesan uji',
  'created_at': '2026-12-09T01:00:00Z',
};

PusherEvent _event(String id) => PusherEvent(
  channelName: _channel,
  eventName: 'MessageSent',
  data: jsonEncode(_message(id)),
);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final pusher = PusherChannelsFlutter.getInstance();
  late List<String> calls;
  late FutureOr<Object?> Function(MethodCall) onNativeCall;
  late ApiClient api;
  late AuthProvider auth;
  late ChatService chat;

  setUp(() {
    calls = [];
    onNativeCall = (_) => null;
    messenger.setMockMethodCallHandler(_transport, (call) async {
      final channel = (call.arguments as Map?)?['channelName'];
      calls.add('${call.method}${channel == null ? '' : ':$channel'}');
      return onNativeCall(call);
    });
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'fixture-chat',
      'user': '{"id":"A"}',
    });
    AuthInterceptor.resetLogoutFlag();
    api = ApiClient(
      onSessionExpired: () => auth.forceLogout(storageCleared: true),
    );
    auth = AuthProvider(api)..updateUser(User(id: 'A'));
    chat = ChatService(
      api,
      pusherKey: 'fixture',
      pusherCluster: 'fixture',
      isSessionActive: () => auth.isSessionActive(auth.sessionRevision),
    );
    auth.attachSessionLifecycle(chat);
  });

  tearDown(() async {
    await chat.dispose();
    auth.dispose();
    messenger.setMockMethodCallHandler(_transport, null);
  });

  test(
    'parallel callers share init and subscribe once for multiple owners',
    () async {
      final initStarted = Completer<void>();
      final allowInit = Completer<void>();
      onNativeCall = (call) async {
        if (call.method == 'init') {
          initStarted.complete();
          await allowInit.future;
        }
        return null;
      };
      final ownerA = Object();
      final ownerB = Object();
      final initialization = chat.ensureInitialized();
      expect(chat.ensureInitialized(), same(initialization));
      final subscription = chat.subscribe('chat', owner: ownerA);
      expect(chat.subscribe('chat', owner: ownerB), same(subscription));
      await initStarted.future;
      expect(calls, ['init']);
      allowInit.complete();
      await Future.wait([initialization, subscription]);
      expect(calls, ['init', 'connect', 'subscribe:$_channel']);

      await chat.unsubscribe('chat', owner: ownerA);
      expect(calls.last, 'subscribe:$_channel');
      await chat.unsubscribe('chat', owner: ownerB);
      expect(calls.last, 'unsubscribe:$_channel');
    },
  );

  test('failed init and failed channel subscribe both allow retry', () async {
    var firstInit = true;
    var firstSubscribe = true;
    onNativeCall = (call) {
      if (call.method == 'init' && firstInit) {
        firstInit = false;
        throw PlatformException(code: 'fixture-init');
      }
      if (call.method == 'subscribe' && firstSubscribe) {
        firstSubscribe = false;
        throw PlatformException(code: 'fixture-subscribe');
      }
      return null;
    };
    final owner = Object();
    await chat.subscribe('chat', owner: owner);
    expect(calls, ['init']);
    await chat.subscribe('chat', owner: owner);
    await chat.subscribe('chat', owner: owner);
    expect(calls, [
      'init',
      'init',
      'connect',
      'subscribe:$_channel',
      'unsubscribe:$_channel',
      'subscribe:$_channel',
    ]);
    expect(pusher.getChannel(_channel), isNotNull);
  });

  test(
    'an owner released during init never subscribes an abandoned channel',
    () async {
      final initBlocked = Completer<void>();
      onNativeCall = (call) =>
          call.method == 'init' ? initBlocked.future : null;
      final owner = Object();
      final pending = chat.subscribe('chat', owner: owner);
      final leaving = chat.unsubscribe('chat', owner: owner);
      initBlocked.complete();
      await Future.wait([pending, leaving]);
      expect(calls, ['init', 'connect']);
      await chat.subscribe('chat', owner: Object());
      expect(calls, ['init', 'connect', 'subscribe:$_channel']);
    },
  );

  test('401 clears the session, attempts every native unsubscribe and drops stale callbacks', () async {
    final syncStarted = Completer<void>();
    final releaseOldSync = Completer<void>();
    var syncRequests = 0;
    api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) async {
      if (request.path == '/users/me') {
        expect(request.headers['Authorization'], 'Bearer fixture-chat');
        handler.resolve(Response(requestOptions: request, statusCode: 401));
        return;
      }
      expect(request.path, '/conversations/chat/messages');
      syncRequests++;
      syncStarted.complete();
      await releaseOldSync.future;
      handler.resolve(
        Response(requestOptions: request, data: [_message('old-sync')]),
      );
    });
    onNativeCall = (call) {
      if (call.method == 'unsubscribe' &&
          call.arguments['channelName'] == _channel) {
        throw PlatformException(code: 'fixture-unsubscribe');
      }
      return null;
    };
    final messages = <ChatMessage>[];
    final syncs = <List<ChatMessage>>[];
    final messageSubscription = chat.messageStream.listen(messages.add);
    final syncSubscription = chat.syncStream.listen(syncs.add);
    addTearDown(messageSubscription.cancel);
    addTearDown(syncSubscription.cancel);

    await chat.subscribe('chat', owner: Object());
    await chat.subscribe('another', owner: Object());
    final oldEvent = pusher.onEvent!;
    final oldReconnect = pusher.onConnectionStateChange!;
    final oldAuthorize = pusher.onAuthorizer!;
    pusher.onSubscriptionSucceeded!(_channel, null);
    oldEvent(_event('before-401'));
    oldReconnect('CONNECTED', 'CONNECTING');
    await syncStarted.future;
    expect(messages.map((message) => message.id), ['before-401']);

    await expectLater(api.me(), throwsA(isA<DioException>()));
    await _settle();
    expect(auth.isAuthenticated, isFalse);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    expect(calls.sublist(4), [
      'unsubscribe:$_channel',
      'unsubscribe:private-conversation.another',
      'disconnect',
    ]);
    chat.didChangeAppLifecycleState(AppLifecycleState.resumed);
    oldEvent(_event('after-401'));

    auth.updateUser(User(id: 'B'));
    await chat.subscribe('chat', owner: Object());
    pusher.onSubscriptionSucceeded!(_channel, null);
    oldEvent(_event('old-callback-after-relogin'));
    oldReconnect('CONNECTED', 'CONNECTING');
    expect(await oldAuthorize(_channel, 'old-socket', null), isNull);
    pusher.onEvent!(_event('new-session'));
    releaseOldSync.complete();
    await _settle();
    expect(messages.map((message) => message.id), [
      'before-401',
      'new-session',
    ]);
    expect(syncs, isEmpty);
    expect(syncRequests, 1);
    expect(calls.where((call) => call == 'connect'), hasLength(2));
  });

  test('manual logout waits for teardown while a new account waits for native init', () async {
    final unsubscribeStarted = Completer<void>();
    final releaseNative = Completer<void>();
    onNativeCall = (call) async {
      if (call.method == 'unsubscribe' && !unsubscribeStarted.isCompleted) {
        unsubscribeStarted.complete();
        await releaseNative.future;
      }
      return null;
    };
    api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
      expect(request.path, '/auth/google');
      handler.resolve(
        Response(
          requestOptions: request,
          data: {
            'token': 'fixture-B',
            'user': {'id': 'B'},
          },
        ),
      );
    });

    await chat.subscribe('chat', owner: Object());
    final logout = auth.logout();
    final login = auth.googleLogin('fixture');
    await unsubscribeStarted.future;
    expect(auth.isLoggingOut, isTrue);
    await chat.ensureInitialized();
    expect(calls, [
      'init',
      'connect',
      'subscribe:$_channel',
      'unsubscribe:$_channel',
    ]);
    releaseNative.complete();
    await logout;
    expect((await login).user.id, 'B');
    await chat.subscribe('chat', owner: Object());
    expect(calls.skip(4), [
      'disconnect',
      'init',
      'connect',
      'subscribe:$_channel',
    ]);
  });

  test(
    'Google account switch invalidates init in flight and serializes new init',
    () async {
      final initStarted = Completer<void>();
      final releaseInit = Completer<void>();
      onNativeCall = (call) async {
        if (call.method == 'init' && !initStarted.isCompleted) {
          initStarted.complete();
          await releaseInit.future;
        }
        return null;
      };
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        handler.resolve(
          Response(
            requestOptions: request,
            data: {
              'token': 'fixture-B',
              'user': {'id': 'B'},
            },
          ),
        );
      });
      final abandoned = chat.subscribe('old-chat', owner: Object());
      await initStarted.future;
      await auth.googleLogin('fixture');
      final current = chat.subscribe('chat', owner: Object());
      await _settle();
      expect(calls, ['init']);
      releaseInit.complete();
      await Future.wait([abandoned, current]);
      expect(calls, [
        'init',
        'disconnect',
        'init',
        'connect',
        'subscribe:$_channel',
      ]);
    },
  );

  test(
    'checkAuth 401 and direct user switch go through chat lifecycle',
    () async {
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        expect(request.path, '/users/me');
        handler.resolve(Response(requestOptions: request, statusCode: 401));
      });
      await chat.subscribe('chat', owner: Object());
      auth.updateUser(User(id: 'B'));
      await chat.subscribe('chat', owner: Object());
      await auth.checkAuth();
      await _settle();
      expect(auth.isAuthenticated, isFalse);
      expect(calls, [
        'init',
        'connect',
        'subscribe:$_channel',
        'unsubscribe:$_channel',
        'disconnect',
        'init',
        'connect',
        'subscribe:$_channel',
        'unsubscribe:$_channel',
        'disconnect',
      ]);
    },
  );

  test('a native subscribe in flight is removed before the next session reuses its channel', () async {
    final subscribeStarted = Completer<void>();
    final releaseSubscribe = Completer<void>();
    onNativeCall = (call) async {
      if (call.method == 'subscribe' && !subscribeStarted.isCompleted) {
        subscribeStarted.complete();
        await releaseSubscribe.future;
      }
      return null;
    };
    final oldOwner = Object();
    final oldSubscription = chat.subscribe('chat', owner: oldOwner);
    await subscribeStarted.future;
    final oldUnsubscribe = chat.unsubscribe('chat', owner: oldOwner);
    auth.updateUser(User(id: 'B'));
    final newSubscription = chat.subscribe('chat', owner: Object());
    expect(calls, ['init', 'connect', 'subscribe:$_channel']);
    releaseSubscribe.complete();
    await Future.wait([oldSubscription, oldUnsubscribe, newSubscription]);
    expect(calls, [
      'init',
      'connect',
      'subscribe:$_channel',
      'unsubscribe:$_channel',
      'disconnect',
      'init',
      'connect',
      'subscribe:$_channel',
    ]);
    expect(pusher.getChannel(_channel), isNotNull);
  });

  test(
    'authorizer checks socket and cancels HTTP authorization on invalidation',
    () async {
      final authorizing = Completer<void>();
      final releaseResponse = Completer<void>();
      onNativeCall = (call) =>
          call.method == 'getSocketId' ? 'current-socket' : null;
      api.dio.httpClientAdapter = FakeHttpClientAdapter((
        request,
        handler,
      ) async {
        expect(request.path, endsWith('/broadcasting/auth'));
        expect(request.data, {
          'socket_id': 'current-socket',
          'channel_name': _channel,
        });
        authorizing.complete();
        await releaseResponse.future;
        handler.resolve(
          Response(requestOptions: request, data: {'auth': 'fixture'}),
        );
      });
      await chat.subscribe('chat', owner: Object());
      final authorize = pusher.onAuthorizer!;
      expect(await authorize(_channel, 'old-socket', null), isNull);
      expect(authorizing.isCompleted, isFalse);
      final pending =
          authorize(_channel, 'current-socket', null) as Future<dynamic>;
      final cancelled = expectLater(
        pending,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await authorizing.future;
      auth.updateUser(User(id: 'B'));
      await cancelled;
      releaseResponse.complete();
    },
  );
}
