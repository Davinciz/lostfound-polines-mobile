import 'dart:async';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/building.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_form_screen.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/location_picker_section.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

final _building = Building(
  id: 'building-1',
  name: 'Gedung Uji',
  code: 'GU',
  type: 'academic',
  latitude: -7.0527,
  longitude: 110.4345,
);

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _enterRequiredFields(WidgetTester tester) async {
  final temporary = Directory.systemTemp.createTempSync('report-test-photo-');
  final photo = File('${temporary.path}/fixture.png')
    ..writeAsBytesSync(img.encodePng(img.Image(width: 8, height: 8)));
  final messenger = tester.binding.defaultBinaryMessenger;
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  messenger.setMockMethodCallHandler(picker, (call) async {
    expect(call.method, 'pickMultiImage');
    return [photo.path];
  });
  messenger.setMockMethodCallHandler(paths, (call) async {
    expect(call.method, 'getTemporaryDirectory');
    return temporary.path;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(picker, null);
    messenger.setMockMethodCallHandler(paths, null);
    temporary.deleteSync(recursive: true);
  });

  await tester.tap(find.text('Galeri'));
  await tester.runAsync(() async {
    final loaded = Completer<void>();
    final images = FileImage(photo).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (_, _) => loaded.complete(),
      onError: (error, stack) => loaded.completeError(error, stack),
    );
    images.addListener(listener);
    try {
      await loaded.future;
    } finally {
      images.removeListener(listener);
    }
  });
  await tester.pumpAndSettle();
  expect(find.byTooltip('Hapus foto 1'), findsOneWidget);
  final title = find.widgetWithText(TextFormField, 'Nama Barang *');
  final description = find.widgetWithText(TextFormField, 'Deskripsi *');
  await tester.ensureVisible(title);
  await tester.enterText(title, 'Dompet hitam');
  await tester.ensureVisible(description);
  await tester.enterText(description, 'Dompet kulit');
}

void _resolve(
  FakeRequestHandler handler,
  RequestOptions request,
  Object? data, {
  int status = 200,
}) {
  handler.resolve(
    Response(requestOptions: request, statusCode: status, data: data),
  );
}

Future<void> _pumpReport(
  WidgetTester tester,
  ApiClient api,
  Widget screen, {
  AuthProvider? auth,
  GlobalKey<NavigatorState>? navigator,
}) async {
  await tester.pumpWidget(
    Provider<ApiClient>.value(
      value: api,
      child: ChangeNotifierProvider<AuthProvider>(
        create: (_) => auth ?? AuthProvider(api),
        child: MaterialApp(home: screen, navigatorKey: navigator),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'auth_token': 'fixture-report',
      'user': '{"id":"me"}',
    });
    AuthInterceptor.resetLogoutFlag();
  });

  testWidgets('submit with a photo but no pin rejects before any upload', (
    tester,
  ) async {
    _phoneSize(tester);
    final requests = <String>[];
    final api = ApiClient()
      ..dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        requests.add(request.path);
        _resolve(handler, request, []);
      });
    await _pumpReport(tester, api, const ReportFormScreen());

    await _enterRequiredFields(tester);
    expect(find.byType(FlutterMap).hitTestable(), findsNothing);
    await tester.tap(find.text('Kirim Laporan'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Tentukan lokasi di peta'),
      ),
      findsOneWidget,
    );
    expect(requests, ['/buildings']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'form preserves pin, building and detail while scrolling on a phone',
    (tester) async {
      _phoneSize(tester);
      var buildingRequests = 0;
      final api = ApiClient()
        ..dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
          expect(request.path, '/buildings');
          buildingRequests++;
          _resolve(handler, request, [_building.toJson()]);
        });
      await _pumpReport(tester, api, const ReportFormScreen());

      final picker = find.byType(LocationPickerSection);
      final map = find.byType(FlutterMap);
      final state = tester.state<LocationPickerSectionState>(picker);
      await tester.ensureVisible(map);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.apartment));
      await tester.pumpAndSettle();
      expect(state.validateLocation(), isNull);
      final detail = find.widgetWithText(
        TextFormField,
        'Detail Lokasi (opsional)',
      );
      await tester.ensureVisible(detail);
      await tester.enterText(detail, 'Depan pintu timur');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Foto Barang *'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(detail);
      await tester.pumpAndSettle();
      expect(tester.state(picker), same(state));
      expect(state.validateLocation(), isNull);
      expect(find.text('Depan pintu timur'), findsOneWidget);
      expect(
        find.descendant(of: picker, matching: find.byIcon(Icons.close)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: picker,
          matching: find.textContaining('Gedung Uji'),
        ),
        findsWidgets,
      );
      expect(buildingRequests, 1);
    },
  );

  testWidgets(
    'upload and create report use the Provider client and honor its 401',
    (tester) async {
      var expiries = 0;
      late final AuthProvider auth;
      final api = ApiClient(
        onSessionExpired: () {
          auth.forceLogout(storageCleared: true);
          expiries++;
        },
      );
      auth = AuthProvider(api)..updateUser(User(id: 'me'));
      final requests = <String>[];
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        requests.add(request.path);
        switch (request.path) {
          case '/buildings':
            _resolve(handler, request, []);
          case '/photos/upload':
            expect(request.data, isA<FormData>());
            _resolve(handler, request, {
              'url': 'https://example.test/photo.jpg',
              'path': 'photo.jpg',
            });
          case '/lost-reports':
            expect(request.data, containsPair('latitude', -7.0527));
            expect(request.headers['Authorization'], 'Bearer fixture-report');
            _resolve(handler, request, {}, status: 401);
          case '/photos/delete':
            _resolve(handler, request, {});
          default:
            fail('Unexpected request ${request.path}');
        }
      });

      await _pumpReport(tester, api, const ReportFormScreen(), auth: auth);
      await _enterRequiredFields(tester);
      final map = find.byType(FlutterMap);
      final center = tester.getCenter(map);
      tester.widget<FlutterMap>(map).options.onTap!(
        TapPosition(center, null),
        const LatLng(-7.0527, 110.4345),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Kirim Laporan'));
        await tester.pump();
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        final submit = find.byType(LoadingButton);
        while (tester.widget<LoadingButton>(submit).isLoading &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
        expect(tester.widget<LoadingButton>(submit).isLoading, isFalse);
      });
      await tester.pumpAndSettle();
      expect(
        requests,
        containsAllInOrder([
          '/buildings',
          '/photos/upload',
          '/lost-reports',
          '/photos/delete',
        ]),
      );
      expect(auth.isAuthenticated, isFalse);
      expect(expiries, 1);
      expect(await storage.read(key: 'auth_token'), isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('report chat 401 on the Provider client keeps the login route', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    late final AuthProvider auth;
    var expiries = 0;
    final api = ApiClient(
      onSessionExpired: () {
        expiries++;
        auth.forceLogout(storageCleared: true);
        unawaited(
          navigator.currentState!.pushAndRemoveUntil<void>(
            MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('Login fixture')),
            ),
            (_) => false,
          ),
        );
      },
    );
    auth = AuthProvider(api)..updateUser(User(id: 'me'));
    final responseGate = Completer<void>();
    api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) async {
      expect(request.method, 'POST');
      expect(request.path, '/conversations');
      expect(request.headers['Authorization'], 'Bearer fixture-report');
      await responseGate.future;
      _resolve(handler, request, {}, status: 401);
    });

    await _pumpReport(
      tester,
      api,
      ReportDetailView(
        data: ReportDetailData(
          isLost: true,
          id: 'report-1',
          title: 'Dompet hitam',
          description: 'Dompet kulit',
          category: 'dompet',
          eventDate: DateTime(2026, 12, 9),
          photoUrls: const [],
          status: 'pending',
          reporterId: 'other',
          latitude: 0,
          longitude: 0,
        ),
      ),
      auth: auth,
      navigator: navigator,
    );
    await tester.tap(find.byTooltip('Chat'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    responseGate.complete();
    await tester.pumpAndSettle();
    expect(expiries, 1);
    expect(auth.isAuthenticated, isFalse);
    expect(await storage.read(key: 'auth_token'), isNull);
    expect(find.text('Login fixture'), findsOneWidget);
  });

  testWidgets('moving the pin clears the previously selected building', (
    tester,
  ) async {
    double? latestLatitude;
    double? latestLongitude;
    String? latestBuildingId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationPickerSection(
            reportType: 'lost',
            initialBuildings: [_building],
            onLocationChanged: (lat, lng, _, buildingId) {
              latestLatitude = lat;
              latestLongitude = lng;
              latestBuildingId = buildingId;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final mapFinder = find.byType(FlutterMap);
    final mapCenter = tester.getCenter(mapFinder);
    await tester.tap(find.byIcon(Icons.apartment));
    await tester.pumpAndSettle();
    expect(latestBuildingId, 'building-1');

    final onMapTap = tester.widget<FlutterMap>(mapFinder).options.onTap!;
    onMapTap(
      TapPosition(mapCenter + const Offset(120, 0), const Offset(120, 150)),
      const LatLng(-7.06, 110.44),
    );
    await tester.pumpAndSettle();

    expect(latestLatitude, isNotNull);
    expect(latestLongitude, isNotNull);
    expect(latestBuildingId, isNull);
  });
}
