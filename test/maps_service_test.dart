import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:campus_lostfound_mobile/services/maps_service.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

void main() {
  group('MapsService', () {
    test('formats a Google Maps URL with positive coordinates', () {
      expect(
        MapsService.googleMapsUri(
          latitude: 1.2345,
          longitude: 123.4567,
        ).toString(),
        'https://maps.google.com/?q=1.2345,123.4567',
      );
    });

    test('preserves negative coordinates in the Google Maps URL', () {
      expect(
        MapsService.googleMapsUri(
          latitude: -6.9876,
          longitude: -110.1234,
        ).toString(),
        'https://maps.google.com/?q=-6.9876,-110.1234',
      );
    });
  });

  group('ReportDetailView Google Maps button', () {
    testWidgets('opens the report coordinates in an external application', (
      tester,
    ) async {
      final launcher = _installFakeLauncher();
      await _pumpReportDetail(tester, latitude: -6.9, longitude: 110.4);

      final button = find.text('Buka di Google Maps');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(launcher.url, 'https://maps.google.com/?q=-6.9,110.4');
      expect(launcher.mode, PreferredLaunchMode.externalApplication);
    });

    testWidgets('shows the button when coordinates are available', (
      tester,
    ) async {
      await _pumpReportDetail(tester, latitude: -6.9, longitude: 110.4);

      final buttonLabel = find.text('Buka di Google Maps');
      expect(buttonLabel, findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Kampus')).dy,
        lessThan(tester.getTopLeft(buttonLabel).dy),
      );

      final button = find.ancestor(
        of: buttonLabel,
        matching: find.byType(ElevatedButton),
      );
      final material = tester.widget<Material>(
        find.descendant(of: button, matching: find.byType(Material)),
      );
      expect(material.color, AppColors.primary);
      expect(material.textStyle?.color, AppColors.onPrimary);
      expect(
        (material.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(12),
      );
      expect(
        tester
            .widget<ElevatedButton>(button)
            .style
            ?.minimumSize
            ?.resolve({})
            ?.height,
        40,
      );
    });

    testWidgets('hides the button when coordinates are unavailable', (
      tester,
    ) async {
      await _pumpReportDetail(tester, latitude: 0, longitude: 0);

      expect(find.text('Buka di Google Maps'), findsNothing);
    });
  });
}

Future<void> _pumpReportDetail(
  WidgetTester tester, {
  required double latitude,
  required double longitude,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final api = ApiClient();
  final auth = AuthProvider(api)..updateUser(User(id: 'viewer'));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ReportDetailView(
          data: ReportDetailData(
            isLost: true,
            id: 'lost-report',
            title: 'Kunci motor',
            description: 'Deskripsi laporan',
            category: 'lainnya',
            eventDate: DateTime(2026, 12, 3),
            photoUrls: const [],
            status: 'pending',
            reporterId: 'reporter',
            latitude: latitude,
            longitude: longitude,
            locationName: 'Kampus',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

_FakeUrlLauncher _installFakeLauncher() {
  final previous = UrlLauncherPlatform.instance;
  final fake = _FakeUrlLauncher();
  UrlLauncherPlatform.instance = fake;
  addTearDown(() => UrlLauncherPlatform.instance = previous);
  return fake;
}

class _FakeUrlLauncher extends UrlLauncherPlatform {
  String? url;
  PreferredLaunchMode? mode;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    this.url = url;
    mode = options.mode;
    return true;
  }
}
