import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/services/whatsapp_service.dart';
import 'package:campus_lostfound_mobile/widgets/claim_actions.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

Map<String, dynamic> claimResponse({
  String status = 'accepted',
  Object? phone = '6281000000001',
}) => {
  'id': 'claim-wa',
  'claimant_id': 'claimant',
  'status': status,
  'reason': 'Saya mengenali barang ini',
  'counterpart_whatsapp': phone,
  'found_report': {
    'id': 'found-wa',
    'code': 'FND-261109-0001',
    'reporter_id': 'receiver',
    'title': 'Dompet biru',
    'status': 'pending',
  },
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
  const launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');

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

  testWidgets('failed initial fetch keeps index detail and hides WhatsApp', (
    tester,
  ) async {
    final api = fakeApi(
      (request, handler) => handler.reject(
        DioException(requestOptions: request, error: StateError('offline')),
      ),
    );
    await pumpClaim(tester, api);
    await tester.pumpAndSettle();
    expect(find.text('Dompet biru'), findsOneWidget);
    expect(find.text('FND-261109-0001'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accept refresh from ClaimActions updates WhatsApp button', (
    tester,
  ) async {
    var getCalls = 0;
    FakeRequestHandler? oldFetchHandler;
    RequestOptions? oldFetchRequest;
    final api = fakeApi((request, handler) {
      if (request.method == 'POST') {
        handler.resolve(
          Response(
            requestOptions: request,
            data: claimResponse(status: 'accepted', phone: null),
          ),
        );
      } else {
        getCalls++;
        if (getCalls == 1) {
          oldFetchHandler = handler;
          oldFetchRequest = request;
          return;
        }
        handler.resolve(
          Response(requestOptions: request, data: claimResponse()),
        );
      }
    });
    await pumpClaim(
      tester,
      api,
      initial: Claim.fromJson(claimResponse(status: 'pending', phone: null)),
    );
    await tester.pump();
    expect(find.text('WhatsApp'), findsNothing);
    await tester.tap(find.text('Cocok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi'));
    await tester.pumpAndSettle();
    expect(find.byType(ClaimActions), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    oldFetchHandler!.resolve(
      Response(
        requestOptions: oldFetchRequest!,
        data: claimResponse(status: 'pending', phone: null),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('WhatsApp URL uses normalized phone and encoded claim context', (
    tester,
  ) async {
    String? launchedUrl;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcherChannel,
      (call) async {
        launchedUrl = (call.arguments as Map)['url'] as String?;
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcherChannel,
        null,
      ),
    );
    final api = fakeApi((request, handler) {
      handler.resolve(Response(requestOptions: request, data: claimResponse()));
    });
    await pumpClaim(tester, api);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(launchedUrl, startsWith('https://wa.me/6281000000001?text='));
    expect(
      Uri.parse(launchedUrl!).queryParameters['text'],
      'Halo, saya ingin membahas claim barang "Dompet biru" '
      '(FND-261109-0001) di Lost&Found.',
    );
  });

  testWidgets('false or throwing launch shows WhatsApp error snackbar', (
    tester,
  ) async {
    for (final shouldThrow in [false, true]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcherChannel,
        (call) async {
          if (shouldThrow) throw PlatformException(code: 'launch_failed');
          return false;
        },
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
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcherChannel,
      null,
    );
  });

  testWidgets('WhatsAppService uses provided phone without reformatting', (
    tester,
  ) async {
    String? launchedUrl;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcherChannel,
      (call) async {
        launchedUrl = (call.arguments as Map)['url'] as String?;
        return true;
      },
    );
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
    expect(launchedUrl, 'https://wa.me/6281000000001?text=halo%20%26%20tes');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcherChannel,
      null,
    );
  });
}
