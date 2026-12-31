import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_http_client_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'fixture-old',
      'user': '{"id":"old"}',
    });
    AuthInterceptor.resetLogoutFlag();
  });

  test(
    'a 401 without a handler leaves the session available to expire',
    () async {
      final adapter = FakeHttpClientAdapter((request, handler) {
        handler.resolve(Response(requestOptions: request, statusCode: 401));
      });
      final standalone = ApiClient()..dio.httpClientAdapter = adapter;
      var expiries = 0;
      final shared = ApiClient(onSessionExpired: () => expiries++)
        ..dio.httpClientAdapter = adapter;

      await expectLater(standalone.me(), throwsA(isA<DioException>()));
      expect(await storage.read(key: 'auth_token'), 'fixture-old');
      expect(await storage.read(key: 'user'), '{"id":"old"}');

      await Future.wait([
        expectLater(shared.me(), throwsA(isA<DioException>())),
        expectLater(shared.me(), throwsA(isA<DioException>())),
      ]);
      expect(expiries, 1);
      expect(await storage.readAll(), isEmpty);
    },
  );

  test(
    'Google 401 and a late 401 from an older token preserve the new session',
    () async {
      var expiries = 0;
      final oldRequest = Completer<void>();
      final sendOldResponse = Completer<void>();
      var loginStatus = 401;
      var holdMe = true;
      final client = ApiClient(onSessionExpired: () => expiries++);
      client.dio.httpClientAdapter = FakeHttpClientAdapter((
        request,
        handler,
      ) async {
        if (request.path == '/auth/google') {
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: loginStatus,
              data: {
                'token': 'fixture-new',
                'user': {'id': 'new'},
              },
            ),
          );
          return;
        }
        if (holdMe) {
          oldRequest.complete();
          await sendOldResponse.future;
        }
        handler.resolve(Response(requestOptions: request, statusCode: 401));
      });

      await expectLater(
        client.googleLogin('fixture'),
        throwsA(isA<DioException>()),
      );
      expect(await storage.read(key: 'auth_token'), 'fixture-old');
      final rejected = expectLater(client.me(), throwsA(isA<DioException>()));
      await oldRequest.future;
      loginStatus = 200;
      await client.googleLogin('fixture');
      sendOldResponse.complete();
      await rejected;
      expect(expiries, 0);
      expect(await storage.read(key: 'auth_token'), 'fixture-new');
      expect((await client.getCachedUser())?.id, 'new');

      holdMe = false;
      await expectLater(client.me(), throwsA(isA<DioException>()));
      expect(expiries, 1);
      expect(await storage.readAll(), isEmpty);
    },
  );
}
