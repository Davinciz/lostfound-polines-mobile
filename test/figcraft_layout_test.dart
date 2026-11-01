import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/screens/laporan/found_report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_screen.dart';
import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    final loader = FontLoader('Plus Jakarta Sans');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(
        rootBundle.load(
          'assets/images/google_fonts/PlusJakartaSans-$weight.ttf',
        ),
      );
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child,
    Size size, {
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>(create: (_) => ApiClient()),
          ChangeNotifierProvider(create: (_) => AuthProvider(ApiClient())),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              padding: const EdgeInsets.only(bottom: 34),
            ),
            child: child!,
          ),
          home: RepaintBoundary(key: const ValueKey('capture'), child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [const Size(390, 844), const Size(320, 640)]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('Login readable at $size and scale $scale', (tester) async {
        await pump(tester, const AuthScreen(), size, scale: scale);
        await tester.ensureVisible(find.text('Masuk dengan Google'));
        expect(tester.takeException(), isNull);
        expect(find.byType(AppLogo), findsOneWidget);
        expect(find.text('Lost &\nFound'), findsNothing);
        if (size.width == 390 &&
            scale == 1 &&
            const bool.fromEnvironment('UI_SCREENSHOTS')) {
          await expectLater(
            find.byKey(const ValueKey('capture')),
            matchesGoldenFile('../build/ui-review/login.png'),
          );
        }
      }, skip: const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID').isEmpty);

      testWidgets(
        'Navigation equal slots, safe area and callbacks $size / $scale',
        (tester) async {
          int? selected;
          var reported = false;
          await pump(
            tester,
            Scaffold(
              bottomNavigationBar: AppBottomNav(
                selectedIndex: 0,
                unreadCount: 120,
                onSelect: (n) => selected = n,
                onReport: () => reported = true,
              ),
            ),
            size,
            scale: scale,
          );
          final buttons = find.byType(IconButton);
          expect(buttons, findsNWidgets(5));
          final centers = List.generate(
            5,
            (i) => tester.getCenter(buttons.at(i)).dx,
          );
          for (var i = 1; i < 4; i++) {
            expect(
              centers[i] - centers[i - 1],
              closeTo(centers[i + 1] - centers[i], 0.01),
            );
          }
          expect(
            tester.getBottomRight(buttons.at(4)).dy,
            lessThan(size.height - 34),
          );
          await tester.tap(find.byTooltip('Chat'));
          expect(selected, 2);
          await tester.tap(find.byTooltip('Buat laporan'));
          expect(reported, isTrue);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('Detail long text and missing category $size / $scale', (
        tester,
      ) async {
        await pump(
          tester,
          ReportDetailView(
            data: ReportDetailData(
              isLost: false,
              id: 'fixture',
              title: 'Dompet kulit cokelat dengan kartu mahasiswa',
              description: 'Dompet ditemukan dekat ruang kelas. Hubungi pelapor untuk verifikasi.',
              category: '',
              eventDate: DateTime.now(),
              photoUrls: const [],
              status: 'pending',
              reporterId: 'reporter',
              reporter: User(
                id: 'reporter',
                name: 'Nama pelapor dengan beberapa kata',
              ),
              latitude: 0,
              longitude: 0,
            ),
          ),
          size,
          scale: scale,
        );
        expect(find.text('Kategori'), findsNothing);
        expect(find.text('Riwayat Status'), findsNothing);
        expect(find.text('Ajukan Claim'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Dilaporkan oleh'), 200);
        expect(find.text('Nama pelapor dengan beberapa kata'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (size.width == 390 &&
            scale == 1 &&
            const bool.fromEnvironment('UI_SCREENSHOTS')) {
          await expectLater(
            find.byKey(const ValueKey('capture')),
            matchesGoldenFile('../build/ui-review/detail.png'),
          );
        }
      });
    }
  }

  testWidgets('Feed cards wrap long titles and keep taps', (tester) async {
    var taps = 0;
    FeedReportCard card(bool featured) => FeedReportCard(
      title: 'Barang dengan judul panjang yang tetap terbaca sepenuhnya',
      isLost: true,
      featured: featured,
      createdAt: DateTime.now(),
      location: 'Gedung dengan nama lokasi sangat panjang',
      onTap: () => taps++,
    );
    await pump(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                card(true),
                const SizedBox(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: card(false)),
                    const SizedBox(width: 14),
                    Expanded(child: card(false)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      const Size(320, 640),
      scale: 1.6,
    );
    await tester.tap(find.byType(FeedReportCard).first);
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Detail keeps category, map pin, reporter and existing claim route',
    (tester) async {
      final report = FoundReport.fromJson({
        'id': 'fixture',
        'reporter_id': 'reporter',
        'title': 'Dompet kulit cokelat',
        'description': 'Dompet ditemukan dekat ruang kelas.',
        'category': 'dompet',
        'latitude': -7.05,
        'longitude': 110.43,
        'location_name': 'Gedung Sekolah A, lantai 2',
        'reporter': {'id': 'reporter', 'name': 'Pelapor Pengujian'},
      });
      await pump(
        tester,
        FoundReportDetailScreen(report: report),
        const Size(390, 844),
      );
      expect(find.text('Dompet'), findsOneWidget);
      await tester.scrollUntilVisible(find.byType(FlutterMap), 160);
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(find.text('Gedung Sekolah A, lantai 2'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Pelapor Pengujian'), 120);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Ajukan Claim'));
      await tester.pumpAndSettle();
      expect(find.byType(ClaimScreen), findsOneWidget);
      expect(
        tester.widget<ClaimScreen>(find.byType(ClaimScreen)).foundReport,
        same(report),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
