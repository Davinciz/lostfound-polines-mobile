import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/widgets/chat_message_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

class _LoopbackHttp extends HttpOverrides {}

void main() {
  testWidgets(
    'private photo loads with bearer, opens a viewer, and hides after account switch',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'auth_token': 'local-test-token',
      });
      final directory = Directory.systemTemp.createTempSync(
        'chat-render-test-',
      );
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        pathProvider,
        (_) async => directory.path,
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(pathProvider, null);
        directory.deleteSync(recursive: true);
      });

      final api = ApiClient();
      final auth = AuthProvider(api)..updateUser(User(id: 'viewer'));
      addTearDown(auth.dispose);
      final observedPaths = <String>[];
      final hadBearer = <bool>[];
      final jpeg = img.encodeJpg(img.Image(width: 64, height: 48));
      await tester.runAsync(() async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          server.listen((request) async {
            observedPaths.add(request.uri.path);
            final authorized =
                request.headers.value(HttpHeaders.authorizationHeader) ==
                'Bearer local-test-token';
            hadBearer.add(authorized);
            if (authorized) {
              request.response.headers.contentType = ContentType(
                'image',
                'jpeg',
              );
              request.response.headers.set(
                HttpHeaders.cacheControlHeader,
                'private, max-age=3600',
              );
              request.response.add(jpeg);
            } else {
              request.response.statusCode = 401;
            }
            await request.response.close();
          });
          try {
            api.dio.options.baseUrl = 'http://127.0.0.1:${server.port}/api';
            final photoUrl =
                '${api.dio.options.baseUrl}/messages/photo-id/image';
            await tester.pumpWidget(
              MultiProvider(
                providers: [
                  Provider<ApiClient>.value(value: api),
                  ChangeNotifierProvider<AuthProvider>.value(value: auth),
                ],
                child: MaterialApp(
                  home: Scaffold(
                    body: SizedBox(
                      width: 240,
                      child: ChatMessagePhoto(
                        messageId: 'photo-id',
                        imageUrl: photoUrl,
                        accountId: auth.user!.id,
                        sessionRevision: auth.sessionRevision,
                      ),
                    ),
                  ),
                ),
              ),
            );
            bool painted() => tester
                .widgetList<RawImage>(find.byType(RawImage))
                .any((widget) => widget.image?.width == 64);
            final deadline = DateTime.now().add(const Duration(seconds: 8));
            while (!painted() && DateTime.now().isBefore(deadline)) {
              await Future<void>.delayed(const Duration(milliseconds: 15));
              await tester.pump(const Duration(milliseconds: 20));
            }

            expect(painted(), isTrue);
            expect(observedPaths, ['/api/messages/photo-id/image']);
            expect(hadBearer, [true]);
            final cache = CachedNetworkImageProvider.defaultCacheManager;
            final oldFile = await cache.putFile(
              photoUrl,
              jpeg,
              key: 'legacy-photo',
            );
            expect(await oldFile.exists(), isTrue);
            final image = tester.widget<Image>(find.byType(Image)).image;
            expect(image, isA<MemoryImage>());
            expect(imageCache.statusForKey(image).live, isTrue);

            await tester.tap(find.bySemanticsLabel('Buka foto'));
            await tester.pumpAndSettle();
            expect(find.byType(InteractiveViewer), findsOneWidget);
            expect(find.byTooltip('Tutup foto'), findsOneWidget);
            expect(painted(), isTrue);

            auth.updateUser(User(id: 'second-account'));
            await tester.pumpAndSettle();
            expect(find.byType(InteractiveViewer), findsNothing);
            expect(find.byType(Image), findsNothing);
            expect(imageCache.statusForKey(image).untracked, isTrue);
            final cacheDeadline = DateTime.now().add(
              const Duration(seconds: 5),
            );
            while (await oldFile.exists() &&
                DateTime.now().isBefore(cacheDeadline)) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
            }
            expect(await oldFile.exists(), isFalse);
            await tester.tap(find.byTooltip('Tutup foto'));
            await tester.pumpAndSettle();
            expect(find.byType(Image), findsNothing);
            expect(observedPaths, ['/api/messages/photo-id/image']);
            await tester.pumpWidget(const SizedBox.shrink());
          } finally {
            await server.close(force: true);
          }
        }, _LoopbackHttp());
      });
    },
  );
}
