import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  for (final (name, initials) in const <(String?, String)>[
    ('Dorama [0.00.00.0.00]', 'D'),
    ('Dorama (IK-2B) Aster', 'DA'),
    ('[0.00.00.0.00]', '?'),
    ('', '?'),
    (null, '?'),
  ]) {
    testWidgets('reporter avatar renders $initials for "$name"', (
      tester,
    ) async {
      await _pumpDetail(
        tester,
        brightness: Brightness.light,
        photoUrls: const [],
        reporter: name == null ? null : User(id: 'reporter', name: name),
      );

      final avatar = find.byType(InitialsAvatar);
      expect(
        find.descendant(of: avatar, matching: find.text(initials)),
        findsOneWidget,
      );
      expect(find.text(name ?? 'Nama tidak tersedia'), findsOneWidget);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('header, full photo and bars use themed depth in $brightness', (
      tester,
    ) async {
      await _pumpDetail(tester, brightness: brightness);

      final headerTitle = find.text('Detail Laporan');
      final header = find.byKey(const ValueKey('report-detail-header-surface'));
      final gallery = find.byType(PageView);
      expect(headerTitle, findsOneWidget);
      expect(gallery, findsOneWidget);
      expect(
        tester.getTopLeft(gallery).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(headerTitle).dy),
      );

      final image = tester.widget<Image>(find.byType(Image).first);
      expect(image.fit, BoxFit.contain);

      final headerDecoration =
          tester.widget<DecoratedBox>(header).decoration as BoxDecoration;
      final bottomDecoration =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(
                      const ValueKey('report-detail-bottom-bar-surface'),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      final colors = brightness == Brightness.dark
          ? AppPalette.dark
          : AppPalette.light;
      expect(headerDecoration.boxShadow, isNotEmpty);
      expect(headerDecoration.border, isA<Border>());
      expect((headerDecoration.border! as Border).bottom.color, colors.border);
      expect(bottomDecoration.boxShadow, isNotEmpty);
      expect(bottomDecoration.border, isA<Border>());
      expect((bottomDecoration.border! as Border).top.color, colors.border);
    });
  }

  testWidgets('claim CTA opens the claim form', (tester) async {
    await _pumpDetail(tester, brightness: Brightness.light);

    final cta = find.text('Ajukan Claim');
    await tester.ensureVisible(cta);
    await tester.tap(cta);
    await tester.pumpAndSettle();

    expect(find.byType(ClaimScreen), findsOneWidget);
  });

  testWidgets('Maps, chat and claim actions use 12 dp corners', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      latitude: -6.9,
      longitude: 110.4,
    );

    final mapsLabel = find.text('Buka di Google Maps');
    await tester.ensureVisible(mapsLabel);
    final mapsButton = tester.widget<ElevatedButton>(
      find.ancestor(of: mapsLabel, matching: find.byType(ElevatedButton)),
    );
    final chatButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.byTooltip('Chat'),
        matching: find.byType(OutlinedButton),
      ),
    );
    final claimButton = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Ajukan Claim'),
        matching: find.byType(ElevatedButton),
      ),
    );

    for (final style in [
      mapsButton.style,
      chatButton.style,
      claimButton.style,
    ]) {
      final shape = style!.shape!.resolve({}) as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(AppTheme.buttonRadius));
    }
  });

  testWidgets('photo carousel updates the active page indicator', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      photoUrls: const [
        'https://example.test/first.jpg',
        'https://example.test/second.jpg',
      ],
    );

    final indicators = find.descendant(
      of: find.byType(Stack).first,
      matching: find.byType(AnimatedContainer),
    );
    List<double> widths() => tester
        .widgetList<AnimatedContainer>(indicators)
        .map((indicator) => indicator.constraints!.maxWidth)
        .toList();

    expect(widths(), [18, 6]);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(widths(), [6, 18]);
  });

  testWidgets('owner and non-pending report keep their expected actions', (
    tester,
  ) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      reporterId: 'viewer',
      status: 'returned',
    );

    expect(
      find.byKey(const ValueKey('report-detail-bottom-bar-surface')),
      findsNothing,
    );

    await _pumpDetail(tester, brightness: Brightness.light, status: 'returned');
    final cta = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Status: Returned'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(cta.onPressed, isNull);
    expect(find.byTooltip('Chat'), findsOneWidget);
  });
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required Brightness brightness,
  String reporterId = 'reporter',
  String status = 'pending',
  double latitude = 0,
  double longitude = 0,
  List<String> photoUrls = const ['https://example.test/item.jpg'],
  User? reporter,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final api = ApiClient();
  final auth = AuthProvider(api)..updateUser(User(id: 'viewer'));
  final theme = brightness == Brightness.dark
      ? AppTheme.darkTheme
      : AppTheme.lightTheme;
  final report = FoundReport(
    id: 'found-report',
    reporterId: reporterId,
    title: 'Dompet biru',
    description: 'Deskripsi laporan',
    category: 'lainnya',
    foundDate: DateTime(2026, 12, 3),
    latitude: latitude,
    longitude: longitude,
    photoUrls: const [],
    status: FoundStatus.fromJson(status),
    createdAt: DateTime(2026, 12, 3),
    updatedAt: DateTime(2026, 12, 3),
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(
        theme: theme,
        home: ReportDetailView(
          data: ReportDetailData(
            isLost: false,
            id: report.id,
            title: report.title,
            description: report.description,
            category: report.category,
            eventDate: report.foundDate,
            photoUrls: photoUrls,
            status: status,
            reporterId: reporterId,
            reporter: reporter,
            latitude: latitude,
            longitude: longitude,
          ),
          foundReport: report,
        ),
      ),
    ),
  );
  await tester.pump();
}
