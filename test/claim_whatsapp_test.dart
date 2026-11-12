import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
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
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>.value(value: ChatService(api)),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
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

  testWidgets('null response and non-accepted status hide WhatsApp', (
    tester,
  ) async {
    for (final response in [
      claimResponse(phone: null),
      claimResponse(status: 'pending', phone: null),
    ]) {
      final api = fakeApi((request, handler) {
        handler.resolve(Response(requestOptions: request, data: response));
      });
      await pumpClaim(tester, api);
      await tester.pumpAndSettle();
      expect(find.text('WhatsApp'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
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
    expect(find.text('WhatsApp'), findsNothing);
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

  testWidgets('chat response wins over a later stale action response', (
    tester,
  ) async {
    var claimGets = 0;
    final api = fakeApi((request, handler) {
      if (request.path == '/claims/claim-wa' && request.method == 'GET') {
        claimGets++;
        final response = switch (claimGets) {
          1 => claimResponse(status: 'pending', phone: null, reason: 'Awal'),
          2 => claimResponse(
            status: 'accepted',
            phone: null,
            reason: 'Chat internal',
          ),
          3 => claimResponse(reason: 'Data chat terbaru'),
          _ => null,
        };
        handler.resolve(Response(requestOptions: request, data: response));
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
    final actions = tester.widget<ClaimActions>(find.byType(ClaimActions));
    actions.onReloadStarted!.call();

    await tester.tap(find.text('Buka Chat'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(claimGets, 3);
    expect(find.text('Data chat terbaru'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);

    actions.onReloaded(
      Claim.fromJson(
        claimResponse(
          status: 'pending',
          phone: null,
          reason: 'Respons aksi lama',
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Data chat terbaru'), findsOneWidget);
    expect(find.text('Respons aksi lama'), findsNothing);
    expect(find.textContaining('Kamu menyetujui claim ini.'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);

    expect(claimGets, 3);
    expect(find.text('Data chat terbaru'), findsOneWidget);
    expect(find.text('Respons aksi lama'), findsNothing);
    expect(find.textContaining('Kamu menyetujui claim ini.'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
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
