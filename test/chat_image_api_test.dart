import 'dart:async';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_http_client_adapter.dart';

class _CacheTrackingApi extends ApiClient {
  _CacheTrackingApi({super.onSessionExpired});

  int purges = 0;

  @override
  Future<void> discardChatPhotos() async {
    purges++;
    await super.discardChatPhotos();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('photo payload accepts null and retains fields on copy', () {
    final photo = ChatMessage.fromJson({
      'message': null,
      'image_url': 'https://example.test/api/messages/photo-id/image',
    }).copyWith(readAt: DateTime.now());

    expect(photo.message, isEmpty);
    expect(photo.imageUrl, endsWith('/photo-id/image'));
    expect(photo.hasImage, isTrue);

    final old = ChatMessage.fromJson({'message': 'Teks lama'});
    expect(old.message, 'Teks lama');
    expect(old.imageUrl, isNull);
    expect(old.hasImage, isFalse);
    expect(ChatMessage.fromJson({}).message, isEmpty);
    expect(ChatMessage.fromJson({'message': ''}).message, isEmpty);
  });

  test('conversation preview parses optional has_image', () {
    final photo = Conversation.fromJson({
      'last_message': {'message': null, 'has_image': true},
    }).lastMessage!;
    expect(photo.hasImage, isTrue);
    expect(photo.message, isEmpty);

    final old = Conversation.fromJson({
      'last_message': {'message': 'Halo'},
    }).lastMessage!;
    expect(old.hasImage, isFalse);
    expect(old.message, 'Halo');
    expect(Conversation.fromJson({'last_message': null}).lastMessage, isNull);
  });

  test(
    'sendMessage posts JSON for text and fresh multipart forms for photos',
    () async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      final api = ApiClient();
      final requests = <RequestOptions>[];
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        requests.add(request);
        handler.resolve(
          Response(
            requestOptions: request,
            statusCode: 201,
            data: {'id': 'sent'},
          ),
        );
      });
      final directory = await Directory.systemTemp.createTemp('chat-api-test-');
      addTearDown(() => directory.delete(recursive: true));
      final photo = await File('${directory.path}/local.jpg')
          .writeAsBytes([0xff, 0xd8, 0xff]);

      await api.sendMessage('thread-id', 'Pesan');
      await api.sendMessage('thread-id', '', image: photo);
      await api.sendMessage('thread-id', 'Caption', image: photo);

      for (final request in requests) {
        expect(request.method, 'POST');
        expect(request.uri.path, '/api/conversations/thread-id/messages');
        expect(request.headers['Authorization'], 'Bearer test-token');
      }
      expect(requests[0].contentType, Headers.jsonContentType);
      expect(requests[0].data, {'message': 'Pesan'});
      for (final request in requests.skip(1)) {
        expect(
          request.contentType,
          startsWith('multipart/form-data; boundary='),
        );
        final file = (request.data as FormData).files.single;
        expect(file.key, 'image');
        expect(file.value.filename, 'chat-photo.jpg');
        expect(file.value.contentType.toString(), 'image/jpeg');
      }
      expect((requests[1].data as FormData).fields, isEmpty);
      expect((requests[2].data as FormData).fields.single.key, 'message');
      expect((requests[2].data as FormData).fields.single.value, 'Caption');
    },
  );

  test(
    'private photo authorization requires the exact endpoint and current token',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'first-account',
      });
      final api = ApiClient();
      api.dio.options.baseUrl = 'https://chat.example.test/api';
      const url = 'https://chat.example.test/api/messages/photo-id/image';

      final first = (await api.chatImageAccess('photo-id', url))!;
      expect(first.url, url);
      expect(first.headers, {'Authorization': 'Bearer first-account'});
      for (final invalidUrl in [
        'http://chat.example.test/api/messages/photo-id/image',
        'https://chat.example.test:444/api/messages/photo-id/image',
        'https://foreign.example.test/api/messages/photo-id/image',
        'https://chat.example.test.evil.test/api/messages/photo-id/image',
        'https://chat.example.test/api/messages/other-id/image',
        '$url?extra=1',
        '$url#fragment',
        'https://name@chat.example.test/api/messages/photo-id/image',
      ]) {
        expect(await api.chatImageAccess('photo-id', invalidUrl), isNull);
      }

      await api.logout();
      expect(await api.chatImageAccess('photo-id', url), isNull);
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'second-account',
      });
      final second = (await api.chatImageAccess('photo-id', url))!;
      expect(second.headers, {'Authorization': 'Bearer second-account'});
    },
  );

  for (final transition in ['logout', '401', 'new Google account']) {
    test('$transition purges photos and cancels prior downloads', () async {
      AuthInterceptor.resetLogoutFlag();
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'session-a'});
      late AuthProvider auth;
      final api = _CacheTrackingApi(
        onSessionExpired: () => auth.forceLogout(storageCleared: true),
      );
      auth = AuthProvider(api)..updateUser(User(id: 'a'));
      addTearDown(auth.dispose);
      final activeRequest = Completer<void>();
      final lateResponse = Completer<void>();
      const path = '/messages/photo-id/image';
      final url = '${api.dio.options.baseUrl}$path';
      api.dio.httpClientAdapter = FakeHttpClientAdapter((
        request,
        handler,
      ) async {
        if (request.uri.path.endsWith(path)) {
          expect(request.headers['Authorization'], 'Bearer session-a');
          activeRequest.complete();
          await lateResponse.future;
          handler.resolve(Response(requestOptions: request, data: [1, 2, 3]));
        } else if (request.path == '/auth/google') {
          handler.resolve(
            Response(
              requestOptions: request,
              data: {
                'token': 'session-b',
                'user': {'id': 'b'},
              },
            ),
          );
        } else {
          handler.resolve(Response(requestOptions: request, statusCode: 401));
        }
      });

      final download = expectLater(
        api.getChatPhoto('photo-id', url),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await activeRequest.future;
      switch (transition) {
        case 'logout':
          await auth.logout();
        case '401':
          await expectLater(api.me(), throwsA(isA<DioException>()));
        case 'new Google account':
          await auth.googleLogin('google-fixture');
      }
      lateResponse.complete();
      await download;
      expect(api.purges, 1);
      if (transition == 'new Google account') {
        expect(auth.user?.id, 'b');
        expect((await api.chatImageAccess('photo-id', url))?.headers, {
          'Authorization': 'Bearer session-b',
        });
      } else {
        expect(auth.isAuthenticated, isFalse);
        expect(await api.chatImageAccess('photo-id', url), isNull);
      }
    });
  }
}
