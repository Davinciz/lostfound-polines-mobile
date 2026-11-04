import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final storage = <String, String>{};
  late ApiClient api;
  late _Adapter adapter;
  int expiredCalls = 0;
  VoidCallback? expired;

  setUp(() {
    AuthInterceptor.resetLogoutFlag();
    expiredCalls = 0;
    expired = null;
    storage.clear();
    storage['auth_token'] = 'dummy-auth-A';
    storage['user'] = 'dummy-cached-user';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final args = call.arguments as Map;
          final key = args['key'] as String;
          switch (call.method) {
            case 'read':
              return storage[key];
            case 'write':
              storage[key] = args['value'] as String;
              return null;
            case 'delete':
              storage.remove(key);
              return null;
          }
          return null;
        });
    adapter = _Adapter();
    api = ApiClient(
      onSessionExpired: () {
        expiredCalls++;
        expired?.call();
      },
    );
    api.dio.httpClientAdapter = adapter;
  });
  tearDown(() {
    api.dio.close(force: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('DELETE uses JSON body, 204, fixed prior bearer and per-request cancellation', () async {
    final snapshot = (await api.captureFcmAuth())!;
    storage['auth_token'] = 'dummy-auth-B';
    final cancellation = CancelToken();
    final originalTimeout = api.dio.options.receiveTimeout;
    final originalHeaders = Map.of(api.dio.options.headers);

    await api.releaseFcmToken(
      'dummy-device',
      auth: snapshot,
      cancelToken: cancellation,
    );

    final request = adapter.requests.single;
    expect(request.method, 'DELETE');
    expect(request.path, '/users/me/fcm-token');
    expect(request.data, {'fcm_token': 'dummy-device'});
    expect(request.contentType, Headers.jsonContentType);
    expect(request.headers['Authorization'], 'Bearer dummy-auth-A');
    expect(request.cancelToken, same(cancellation));
    expect(storage['auth_token'], 'dummy-auth-B');
    expect(api.dio.options.receiveTimeout, originalTimeout);
    expect(api.dio.options.headers, originalHeaders);
  });

  test(
    'DELETE 401 does not expire session, recurse or clear credentials',
    () async {
      adapter.status = 401;
      final snapshot = (await api.captureFcmAuth())!;
      await expectLater(
        api.releaseFcmToken(
          'dummy-device',
          auth: snapshot,
          cancelToken: CancelToken(),
        ),
        throwsA(isA<DioException>()),
      );
      expect(expiredCalls, 0);
      expect(storage['auth_token'], 'dummy-auth-A');
      expect(adapter.requests.length, 1);
    },
  );

  test('cancelled cleanup does not dispatch a request later', () async {
    final snapshot = (await api.captureFcmAuth())!;
    final cancellation = CancelToken()..cancel();
    await expectLater(
      api.releaseFcmToken(
        'dummy-device',
        auth: snapshot,
        cancelToken: cancellation,
      ),
      throwsA(isA<DioException>()),
    );
    expect(adapter.requests, isEmpty);
  });

  test('in-flight DELETE cancellation reaches adapter and late response cannot clear B', () async {
    final snapshot = (await api.captureFcmAuth())!;
    final cancellation = CancelToken();
    adapter.pending = Completer<ResponseBody>();
    final request = api.releaseFcmToken(
      'dummy-device',
      auth: snapshot,
      cancelToken: cancellation,
    );
    final expectation = expectLater(request, throwsA(isA<DioException>()));
    while (adapter.requests.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    cancellation.cancel();
    await expectation;
    storage['auth_token'] = 'dummy-auth-B';
    adapter.pending!.complete(ResponseBody.fromString('', 204));
    await Future<void>.delayed(Duration.zero);
    expect(adapter.cancellationObserved, isTrue);
    expect(storage['auth_token'], 'dummy-auth-B');
    expect(expiredCalls, 0);
  });

  test('late PUT 401 from A cannot expire the new B session', () async {
    final snapshot = (await api.captureFcmAuth())!;
    adapter.pending = Completer<ResponseBody>();
    final upload = api.updateFcmToken(
      'dummy-device',
      auth: snapshot,
      cancelToken: CancelToken(),
    );
    final expectation = expectLater(upload, throwsA(isA<DioException>()));
    while (adapter.requests.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    storage['auth_token'] = 'dummy-auth-B';
    storage['user'] = 'cached-B';
    AuthInterceptor.resetLogoutFlag();
    adapter.pending!.complete(ResponseBody.fromString('{}', 401));
    await expectation;
    expect(expiredCalls, 0);
    expect(storage['auth_token'], 'dummy-auth-B');
    expect(storage['user'], 'cached-B');
  });

  test('ordinary authenticated 401 clears storage and forces local state without DELETE', () async {
    final auth = AuthProvider(api)..updateUser(User(id: 'A'));
    final lifecycle = _Lifecycle();
    auth.attachSessionLifecycle(lifecycle);
    expired = auth.forceLogout;
    adapter.status = 401;
    await expectLater(api.me(), throwsA(isA<DioException>()));
    await Future<void>.delayed(Duration.zero);
    expect(storage, isEmpty);
    expect(auth.isAuthenticated, isFalse);
    expect(lifecycle.invalidations, 1);
    expect(lifecycle.cleanupCalls, 0);
    expect(
      adapter.requests.every((request) => request.method != 'DELETE'),
      isTrue,
    );
    auth.dispose();
  });

  test(
    'FCM error logging does not print token, bearer, body or exception text',
    () async {
      final snapshot = (await api.captureFcmAuth())!;
      adapter.status = 500;
      adapter.response = jsonEncode({
        'message': 'dummy-device dummy-auth-A private-body',
      });
      final messages = <String>[];
      final originalPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        messages.add(message ?? '');
      };
      try {
        await expectLater(
          api.releaseFcmToken(
            'dummy-device',
            auth: snapshot,
            cancelToken: CancelToken(),
          ),
          throwsA(isA<DioException>()),
        );
        expect(messages, isEmpty);
      } finally {
        debugPrint = originalPrint;
      }
    },
  );
}

class _Adapter implements HttpClientAdapter {
  int status = 204;
  String response = '';
  final requests = <RequestOptions>[];
  Completer<ResponseBody>? pending;
  bool cancellationObserved = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    unawaited(
      cancelFuture?.then((_) {
        cancellationObserved = true;
      }),
    );
    return pending?.future ??
        ResponseBody.fromString(
          response,
          status,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
  }

  @override
  void close({bool force = false}) {}
}

class _Lifecycle implements AuthSessionLifecycle {
  int invalidations = 0;
  int cleanupCalls = 0;
  @override
  void invalidateSession() {
    invalidations++;
  }

  @override
  Future<void> endSession() async {
    cleanupCalls++;
  }
}
