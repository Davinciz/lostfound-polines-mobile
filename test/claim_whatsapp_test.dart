import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/services/whatsapp_service.dart';
import 'package:campus_lostfound_mobile/widgets/claim_actions.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/fake_http_client_adapter.dart';

Map<String, dynamic> claimResponse({
  String status = 'accepted',
  Object? phone = '6281000000001',
  String reason = 'Saya mengenali barang ini',
}) => {
  'id': 'claim-wa',
  'claimant_id': 'claimant',
  'status': status,
  'reason': reason,
  'counterpart_whatsapp': phone,
  'found_report': {
    'id': 'found-wa',
    'code': 'FND-261109-0001',
    'reporter_id': 'receiver',
    'title': 'Dompet biru',
    'status': 'pending',
  },
};

Map<String, dynamic> conversationResponse() => {
  'id': 'conversation-wa',
  'claim_id': 'claim-wa',
  'other_user': {'id': 'claimant', 'name': 'Pengaju claim'},
  'unread_count': 0,
  'created_at': '2026-11-09T00:00:00Z',
  'updated_at': '2026-11-09T00:00:00Z',
};

Claim indexClaim() =>
    Claim.fromJson(claimResponse(phone: null)..remove('counterpart_whatsapp'));

ApiClient fakeApi(FakeRequestCallback handler) {
  final api = ApiClient();
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = FakeHttpClientAdapter(handler);
  return api;
}

Future<void> pumpClaim(
  WidgetTester tester,
  ApiClient api, {
  Claim? initial,
  String user = 'receiver',
}) async {
  final auth = AuthProvider(api)..updateUser(User(id: user, name: user));
  final unreadBadge = UnreadBadgeNotifier(
    loadConversations: () async => const [],
    isSessionActive: () => auth.isAuthenticated && !auth.isLoggingOut,
  );
  addTearDown(unreadBadge.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>.value(value: ChatService(api)),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unreadBadge),
      ],
      child: MaterialApp(
        home: ClaimDetailScreen(claim: initial ?? indexClaim()),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('index claim refresh adds WhatsApp when response has number', (
    tester,
  ) async {
    var calls = 0;
    final api = fakeApi((request, handler) {
      calls++;
      expect(request.method, 'GET');
      expect(request.path, '/claims/claim-wa');
      handler.resolve(Response(requestOptions: request, data: claimResponse()));
    });
    await pumpClaim(tester, api);
    expect(find.text('Dompet biru'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  for (final (label, status, phone, visible) in [
    ('pending with a number', ClaimStatus.pending, '6281000000001', true),
    ('pending with null', ClaimStatus.pending, null, false),
    ('pending with an empty number', ClaimStatus.pending, '', false),
    ('pending with whitespace', ClaimStatus.pending, ' \t ', false),
    ('accepted with a number', ClaimStatus.accepted, '6281000000001', true),
    ('accepted with null', ClaimStatus.accepted, null, false),
    ('returned with a number', ClaimStatus.returned, '6281000000001', false),
    ('rejected with a number', ClaimStatus.rejected, '6281000000001', false),
    ('withdrawn with a number', ClaimStatus.withdrawn, '6281000000001', false),
  ]) {
    testWidgets('WhatsApp visibility for $label', (tester) async {
      final visibility = visible ? findsOneWidget : findsNothing;
      final api = fakeApi((request, handler) {
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(status: status.name, phone: phone),
          ),
        );
      });
      await pumpClaim(
        tester,
        api,
        initial: Claim(
          id: 'claim-wa',
          status: status,
          reason: 'Data awal',
          counterpartWhatsapp: phone,
        ),
      );
      expect(find.text('WhatsApp'), visibility);
      await tester.pumpAndSettle();
      expect(find.text('Dompet biru'), findsOneWidget);
      expect(find.text('WhatsApp'), visibility);
    });
  }

  testWidgets('pending claim shows WhatsApp while initial GET is held', (
    tester,
  ) async {
    final refreshSeen = Completer<void>();
    final releaseRefresh = Completer<void>();
    final api = fakeApi((request, handler) async {
      expect(request.method, 'GET');
      expect(request.path, '/claims/claim-wa');
      refreshSeen.complete();
      await releaseRefresh.future;
      handler.resolve(
        Response(
          requestOptions: request,
          data: claimResponse(status: 'pending', phone: null),
        ),
      );
    });

    await pumpClaim(
      tester,
      api,
      initial: Claim.fromJson(claimResponse(status: 'pending')),
    );
    expect(find.text('WhatsApp'), findsOneWidget);
    await _pumpUntil(tester, () => refreshSeen.isCompleted);
    expect(find.text('WhatsApp'), findsOneWidget);

    releaseRefresh.complete();
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed initial refresh hides number from a stale snapshot', (
    tester,
  ) async {
    final api = fakeApi(
      (request, handler) => handler.reject(
        DioException(requestOptions: request, error: StateError('offline')),
      ),
    );
    await pumpClaim(tester, api, initial: Claim.fromJson(claimResponse()));
    expect(find.text('WhatsApp'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Dompet biru'), findsOneWidget);
    expect(find.text('FND-261109-0001'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accept refresh from ClaimActions updates WhatsApp button', (
    tester,
  ) async {
    final releaseInitialFetch = Completer<void>();
    var getCalls = 0;
    final api = fakeApi((request, handler) {
      if (request.method == 'POST') {
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(
              status: 'accepted',
              phone: null,
              reason: 'Hasil aksi',
            ),
          ),
        );
      } else {
        getCalls++;
        if (getCalls == 1) {
          return releaseInitialFetch.future.then((_) {
            handler.resolve(
              Response(
                requestOptions: request,
                data: claimResponse(status: 'pending', phone: null),
              ),
            );
          });
        }
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(reason: 'Data aksi terbaru'),
          ),
        );
      }
    });
    await pumpClaim(
      tester,
      api,
      initial: Claim.fromJson(claimResponse(status: 'pending', phone: null)),
    );
    for (var attempt = 0; attempt < 5 && getCalls == 0; attempt++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(getCalls, 1);
    expect(find.text('WhatsApp'), findsNothing);
    await tester.tap(find.text('Cocok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi'));
    await tester.pumpAndSettle();
    expect(find.byType(ClaimActions), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    releaseInitialFetch.complete();
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Data aksi terbaru'), findsOneWidget);
    expect(find.text('Respons awal lama'), findsNothing);
  });

  testWidgets('failed refresh after returning from chat hides stale number', (
    tester,
  ) async {
    var claimGets = 0;
    final api = fakeApi((request, handler) {
      if (request.path == '/conversations' && request.method == 'POST') {
        handler.resolve(
          Response(requestOptions: request, data: conversationResponse()),
        );
      } else if (request.path == '/conversations/conversation-wa/messages') {
        handler.resolve(Response(requestOptions: request, data: []));
      } else if (request.path == '/claims/claim-wa' &&
          request.method == 'GET') {
        claimGets++;
        if (claimGets == 3) {
          handler.reject(DioException(requestOptions: request));
        } else {
          handler.resolve(
            Response(requestOptions: request, data: claimResponse()),
          );
        }
      } else {
        handler.reject(DioException(requestOptions: request));
      }
    });
    await pumpClaim(tester, api);
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);

    await tester.tap(find.text('Buka Chat'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(claimGets, 3);
    expect(find.text('Dompet biru'), findsOneWidget);
    expect(find.text('FND-261109-0001'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chat GET wins when older action GET completes last', (
    tester,
  ) async {
    _useTallViewport(tester);
    final actionGetSeen = Completer<void>();
    final chatGetSeen = Completer<void>();
    final releaseActionGet = Completer<void>();
    final releaseChatGet = Completer<void>();
    var claimGets = 0;
    final api = fakeApi((request, handler) async {
      if (request.path == '/claims/claim-wa' && request.method == 'GET') {
        claimGets++;
        if (claimGets == 1) {
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(
                status: 'pending',
                phone: null,
                reason: 'Awal',
              ),
            ),
          );
        } else if (claimGets == 2) {
          actionGetSeen.complete();
          await releaseActionGet.future;
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(
                status: 'pending',
                phone: '6281000000001',
                reason: 'GET aksi lama',
              ),
            ),
          );
        } else if (claimGets == 3) {
          // ChatScreen loads the claim while the detail route is covered.
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(status: 'accepted', phone: null),
            ),
          );
        } else if (claimGets == 4) {
          chatGetSeen.complete();
          await releaseChatGet.future;
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(
                status: 'accepted',
                phone: null,
                reason: 'GET chat terbaru',
              ),
            ),
          );
        } else {
          handler.reject(DioException(requestOptions: request));
        }
      } else if (request.path == '/claims/claim-wa/accept' &&
          request.method == 'POST') {
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(status: 'accepted', phone: null),
          ),
        );
      } else if (request.path == '/conversations' && request.method == 'POST') {
        handler.resolve(
          Response(requestOptions: request, data: conversationResponse()),
        );
      } else if (request.path == '/conversations/conversation-wa/messages') {
        handler.resolve(Response(requestOptions: request, data: []));
      } else {
        handler.reject(DioException(requestOptions: request));
      }
    });
    await pumpClaim(
      tester,
      api,
      initial: Claim.fromJson(
        claimResponse(status: 'pending', phone: null, reason: 'Awal'),
      ),
    );
    await tester.pumpAndSettle();
    final originalActionsState = tester.state(find.byType(ClaimActions));
    await _acceptThroughUi(tester);
    await _pumpUntil(tester, () => actionGetSeen.isCompleted);
    await tester.tap(find.text('Buka Chat'));
    await _pumpUntil(
      tester,
      () => find.byType(ChatScreen).evaluate().isNotEmpty,
    );
    await tester.pageBack();
    await _pumpUntil(tester, () => chatGetSeen.isCompleted);
    await _pumpFor(tester, const Duration(milliseconds: 400));
    expect(originalActionsState.mounted, isTrue);

    // Deliver the newer chat GET first, then the older action follow-up last.
    releaseChatGet.complete();
    await _pumpUntil(
      tester,
      () => find.text('GET chat terbaru').evaluate().isNotEmpty,
    );
    expect(find.text('Diterima'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    releaseActionGet.complete();
    await tester.pumpAndSettle();

    expect(find.text('Diterima'), findsOneWidget);
    expect(claimGets, 4);
    expect(find.text('GET chat terbaru'), findsOneWidget);
    expect(find.text('GET aksi lama'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('later action GET wins over an older chat GET completing last', (
    tester,
  ) async {
    _useTallViewport(tester);
    final actionPostSeen = Completer<void>();
    final releaseActionPost = Completer<void>();
    final chatGetSeen = Completer<void>();
    final releaseChatGet = Completer<void>();
    final actionGetSeen = Completer<void>();
    final releaseActionGet = Completer<void>();
    var claimGets = 0;
    final api = fakeApi((request, handler) async {
      if (request.path == '/claims/claim-wa' && request.method == 'GET') {
        claimGets++;
        if (claimGets == 1) {
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(
                status: 'pending',
                phone: null,
                reason: 'Awal',
              ),
            ),
          );
        } else if (claimGets == 2) {
          // ChatScreen's own load completes before the detail route returns.
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(status: 'accepted', phone: null),
            ),
          );
        } else if (claimGets == 3) {
          chatGetSeen.complete();
          await releaseChatGet.future;
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(
                status: 'pending',
                phone: null,
                reason: 'GET chat lama',
              ),
            ),
          );
        } else if (claimGets == 4) {
          actionGetSeen.complete();
          await releaseActionGet.future;
          handler.resolve(
            Response(
              requestOptions: request,
              data: claimResponse(reason: 'GET aksi terbaru'),
            ),
          );
        } else {
          handler.reject(DioException(requestOptions: request));
        }
      } else if (request.path == '/claims/claim-wa/accept' &&
          request.method == 'POST') {
        actionPostSeen.complete();
        await releaseActionPost.future;
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(status: 'accepted', phone: null),
          ),
        );
      } else if (request.path == '/conversations' && request.method == 'POST') {
        handler.resolve(
          Response(requestOptions: request, data: conversationResponse()),
        );
      } else if (request.path == '/conversations/conversation-wa/messages') {
        handler.resolve(Response(requestOptions: request, data: []));
      } else {
        handler.reject(DioException(requestOptions: request));
      }
    });
    await pumpClaim(
      tester,
      api,
      initial: Claim.fromJson(
        claimResponse(status: 'pending', phone: null, reason: 'Awal'),
      ),
    );
    await tester.pumpAndSettle();
    await _tapAcceptAndWaitForPost(tester, actionPostSeen);
    await tester.tap(find.text('Buka Chat'));
    await _pumpUntil(
      tester,
      () => find.byType(ChatScreen).evaluate().isNotEmpty,
    );
    await tester.pageBack();
    await _pumpUntil(tester, () => chatGetSeen.isCompleted);

    // The action completes after returning from chat, so its follow-up GET has
    // the newer request version even though the chat GET is still pending.
    releaseActionPost.complete();
    await _pumpUntil(tester, () => actionGetSeen.isCompleted);
    releaseActionGet.complete();
    await _pumpUntil(tester, () => find.text('WhatsApp').evaluate().isNotEmpty);
    expect(find.text('Diterima'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    releaseChatGet.complete();
    await tester.pumpAndSettle();

    expect(find.text('Diterima'), findsOneWidget);
    expect(claimGets, 4);
    expect(find.text('GET aksi terbaru'), findsOneWidget);
    expect(find.text('GET chat lama'), findsNothing);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'late successful claim refresh does not update a disposed screen',
    (tester) async {
      final releaseRefresh = Completer<void>();
      final refreshSeen = Completer<void>();
      final responseSent = Completer<void>();
      final api = fakeApi((request, handler) async {
        expect(request.method, 'GET');
        expect(request.path, '/claims/claim-wa');
        refreshSeen.complete();
        await releaseRefresh.future;
        handler.resolve(
          Response(requestOptions: request, data: claimResponse()),
        );
        responseSent.complete();
      });
      await pumpClaim(tester, api);
      final screenState = tester.state(find.byType(ClaimDetailScreen));
      await _pumpUntil(tester, () => refreshSeen.isCompleted);
      expect(screenState.mounted, isTrue);
      expect(responseSent.isCompleted, isFalse);

      await tester.pumpWidget(const SizedBox());
      expect(screenState.mounted, isFalse);
      releaseRefresh.complete();
      await _pumpUntil(tester, () => responseSent.isCompleted);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('late failed claim refresh does not update a disposed screen', (
    tester,
  ) async {
    final releaseRefresh = Completer<void>();
    final refreshSeen = Completer<void>();
    final api = fakeApi((request, handler) async {
      refreshSeen.complete();
      await releaseRefresh.future;
      handler.reject(DioException(requestOptions: request));
    });
    await pumpClaim(tester, api);
    await _pumpUntil(tester, () => refreshSeen.isCompleted);

    await tester.pumpWidget(const SizedBox());
    releaseRefresh.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('WhatsApp URL uses normalized phone and encoded claim context', (
    tester,
  ) async {
    final launcher = _installFakeLauncher();
    final api = fakeApi((request, handler) {
      handler.resolve(Response(requestOptions: request, data: claimResponse()));
    });
    await pumpClaim(tester, api);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(launcher.url, startsWith('https://wa.me/6281000000001?text='));
    expect(launcher.mode, PreferredLaunchMode.externalApplication);
    expect(
      Uri.parse(launcher.url!).queryParameters['text'],
      'Halo, saya ingin membahas claim barang "Dompet biru" '
      '(FND-261109-0001) di Lost&Found.',
    );
  });

  testWidgets('false or throwing launch shows WhatsApp error snackbar', (
    tester,
  ) async {
    for (final shouldThrow in [false, true]) {
      _installFakeLauncher(
        result: false,
        error: shouldThrow ? PlatformException(code: 'launch_failed') : null,
      );
      final api = fakeApi((request, handler) {
        handler.resolve(
          Response(requestOptions: request, data: claimResponse()),
        );
      });
      await pumpClaim(tester, api);
      await tester.pumpAndSettle();
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(find.text('Tidak bisa membuka WhatsApp'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('WhatsAppService uses provided phone without reformatting', (
    tester,
  ) async {
    final launcher = _installFakeLauncher();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => WhatsAppService.openWhatsApp(
              context: context,
              phoneNumber: '6281000000001',
              message: 'halo & tes',
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(launcher.url, 'https://wa.me/6281000000001?text=halo%20%26%20tes');
  });
}

Future<void> _acceptThroughUi(WidgetTester tester) async {
  await tester.tap(find.text('Cocok'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Konfirmasi'));
}

Future<void> _tapAcceptAndWaitForPost(
  WidgetTester tester,
  Completer<void> postSeen,
) async {
  await _acceptThroughUi(tester);
  await _pumpUntil(tester, () => postSeen.isCompleted);
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 100 && !condition(); i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(condition(), isTrue, reason: 'Kondisi tidak tercapai setelah 2 detik');
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  var elapsed = Duration.zero;
  while (elapsed < duration) {
    const interval = Duration(milliseconds: 20);
    await tester.pump(interval);
    elapsed += interval;
  }
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

_FakeUrlLauncher _installFakeLauncher({
  bool result = true,
  PlatformException? error,
}) {
  final previous = UrlLauncherPlatform.instance;
  final fake = _FakeUrlLauncher(result: result, error: error);
  UrlLauncherPlatform.instance = fake;
  addTearDown(() => UrlLauncherPlatform.instance = previous);
  return fake;
}

class _FakeUrlLauncher extends UrlLauncherPlatform {
  final bool result;
  final PlatformException? error;
  String? url;
  PreferredLaunchMode? mode;

  _FakeUrlLauncher({required this.result, this.error});

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    this.url = url;
    mode = options.mode;
    if (error case final error?) throw error;
    return result;
  }
}
