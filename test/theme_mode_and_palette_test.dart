import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/main.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/intro_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';
import 'package:campus_lostfound_mobile/services/theme_controller.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';
import 'package:campus_lostfound_mobile/widgets/app_surface.dart';
import 'package:campus_lostfound_mobile/widgets/chat_report_reference.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_http_client_adapter.dart';

class _PendingAuthApi extends ApiClient {
  final _authentication = Completer<bool>();

  @override
  Future<bool> isAuthenticated() => _authentication.future;
}

void _expectTextContrast(Color foreground, Color background, String pair) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = math.max(foregroundLuminance, backgroundLuminance);
  final darker = math.min(foregroundLuminance, backgroundLuminance);
  expect(
    (lighter + 0.05) / (darker + 0.05),
    greaterThanOrEqualTo(4.5),
    reason: pair,
  );
}

Future<void> _expectC1WordmarkPixels(ui.Picture picture, bool dark) async {
  const width = 632;
  const height = 132;
  const gold = 0xF5C400FF;
  const ink = 0x111111FF;
  final image = await picture.toImage(width, height);
  addTearDown(image.dispose);
  final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  int rgbaAt(int x, int y) => pixels.getUint32(4 * (y * width + x));

  expect(rgbaAt(4, 4), 0, reason: 'transparent background');
  expect(rgbaAt(78, 47), dark ? 0 : 0xFFF9E6FF, reason: 'open lens');
  expect(rgbaAt(10, 20), dark ? 0xFFFFFFFF : ink, reason: 'L stem');
  expect(rgbaAt(130, 44), gold, reason: 'gold inner ring');
  expect(rgbaAt(99, 40), ink, reason: 'ink pin center');
  expect(rgbaAt(99, 50), gold, reason: 'pin fill');
  expect(rgbaAt(132, 77), gold, reason: 'handle ring');
  expect(rgbaAt(263, 65), gold, reason: 'ampersand');
  expect(rgbaAt(30, 119) & 0xff, dark ? 89 : 71, reason: 'muted line alpha');
  expect(rgbaAt(316, 119), gold, reason: 'center diamond');
  expect(rgbaAt(400, 119), gold, reason: 'right accent');
}

Finder _embossedSurfaceOf(Finder content) => find.ancestor(
  of: content,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).boxShadow != null,
  ),
);

BoxDecoration _expectSurface(WidgetTester tester, Finder surface, bool dark) {
  final decoration =
      tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
  expect(decoration.color, Color(dark ? 0xFF1A1A1E : 0xFFFFFFFF));
  if (dark) {
    final gradient = decoration.gradient! as LinearGradient;
    expect(gradient.colors, [const Color(0xFF222226), const Color(0xFF1A1A1E)]);
    expect(gradient.begin, Alignment.topCenter);
    expect(gradient.end, Alignment.bottomCenter);
    expect(gradient.stops, isNull);
    expect(decoration.boxShadow, const [
      BoxShadow(color: Color(0x52000000), offset: Offset(0, 4), blurRadius: 12),
    ]);
  } else {
    expect(decoration.gradient, isNull);
    expect(decoration.boxShadow, const [
      BoxShadow(color: Color(0x0F000000), offset: Offset(0, 2), blurRadius: 8),
      BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 2),
    ]);
  }
  return decoration;
}

Color _kindColor(bool dark, bool isLost) => isLost
    ? Color(dark ? 0xFFFB923C : 0xFFA84106)
    : Color(dark ? 0xFF4ADE80 : 0xFF15803D);

void _expectCardLabel(WidgetTester tester, Finder label, Color color) {
  final surface = _embossedSurfaceOf(label);
  final decoration =
      tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
  expect(tester.widget<Text>(label).style?.color, color);
  final gradient = decoration.gradient as LinearGradient?;
  if (gradient == null) {
    _expectTextContrast(color, decoration.color!, 'label on card surface');
  } else {
    final rect = tester.getRect(surface);
    final labelBounds = tester.getRect(label);
    for (final y in [labelBounds.top, labelBounds.bottom]) {
      final fraction = ((y - rect.top) / rect.height).clamp(0.0, 1.0);
      final background = Color.lerp(
        gradient.colors.first,
        gradient.colors.last,
        fraction,
      )!;
      _expectTextContrast(color, background, 'label on the card gradient');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('id_ID'));

  for (final (name, theme, assetName) in [
    ('Light', AppTheme.lightTheme, 'lostfound-logo-simple.svg'),
    ('Dark', AppTheme.darkTheme, 'lostfound-logo-dark-simple.svg'),
  ]) {
    testWidgets('$name theme renders the official wordmark', (tester) async {
      final svg = find.byType(SvgPicture);
      final logo = find.byType(AppLogo);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(body: Center(child: AppLogo())),
          ),
        );
        final widget = tester.widget<SvgPicture>(svg);
        expect(widget.semanticsLabel, 'Lost&Found');
        final loader = widget.bytesLoader;
        expect(
          loader,
          isA<SvgAssetLoader>().having(
            (asset) => asset.assetName,
            'asset path',
            'assets/images/logo/$assetName',
          ),
        );
        final context = tester.element(svg);
        final picture = await vg.loadPicture(loader, context);
        addTearDown(picture.picture.dispose);
        expect(picture.size, const Size(632, 132));
        await _expectC1WordmarkPixels(
          picture.picture,
          theme.brightness == Brightness.dark,
        );
        final asset = loader as SvgAssetLoader;
        final bundle = asset.assetBundle ?? DefaultAssetBundle.of(context);
        final source = await bundle.loadString(asset.assetName);
        expect(source, isNot(contains(RegExp(r'<(text|image)\b'))));
      });
      await tester.pumpAndSettle();

      final renderedLogo = find.descendant(
        of: svg,
        matching: find.byType(FittedBox),
      );
      expect(renderedLogo, findsOneWidget);
      final size = tester.getSize(logo);
      expect(size.width, 180);
      expect(size.height, closeTo(180 * 132 / 632, 0.1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name Intro uses the C1 SVG and Lost&Found title', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        CampusLostFoundApp(
          apiClient: _PendingAuthApi(),
          initialThemeMode: theme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
        ),
      );
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
        'Lost&Found',
      );
      final intro = find.byType(IntroScreen);
      final logo = find.descendant(of: intro, matching: find.byType(AppLogo));
      final svg = find.descendant(of: logo, matching: find.byType(SvgPicture));
      final loader =
          tester.widget<SvgPicture>(svg).bytesLoader as SvgAssetLoader;
      expect(loader.assetName, 'assets/images/logo/$assetName');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('Light theme exposes the updated contrast colors', () {
    final palette = AppTheme.lightTheme.extension<AppPalette>()!;
    expect(palette.textSecondary, const Color(0xFF526071));
    expect(palette.navInactive, palette.textSecondary);
    expect(palette.warning, const Color(0xFFA84106));
    expect(palette.labelLost, palette.warning);
    expect(palette.danger, const Color(0xFFB91C1C));
    expect(AppColors.textLight, palette.textSecondary);
    expect(AppColors.navInactive, palette.navInactive);
    expect(AppColors.labelLost, palette.labelLost);
    expect(AppColors.pending, palette.warning);
    expect(AppColors.rejected, palette.danger);
    _expectTextContrast(palette.navInactive, palette.surface, 'nav on surface');
    _expectTextContrast(palette.navInactive, palette.bg, 'nav on canvas');
  });

  for (final (name, theme) in [
    ('Light', AppTheme.lightTheme),
    ('Dark', AppTheme.darkTheme),
  ]) {
    final dark = theme.brightness == Brightness.dark;
    final border = Color(dark ? 0xFF34343B : 0xFFE2E8F0);

    testWidgets('$name shared card and standalone surface use the theme', (
      tester,
    ) async {
      const radius = BorderRadius.all(Radius.circular(24));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                Builder(
                  builder: (context) => DecoratedBox(
                    decoration: AppTheme.surfaceDecoration(
                      context,
                      borderRadius: radius,
                    ),
                    child: const Text('Decoration'),
                  ),
                ),
                const AppSurfaceCard(child: Text('Card')),
              ],
            ),
          ),
        ),
      );

      final canvas = Color(dark ? 0xFF0A0A0A : 0xFFF4F5F7);
      expect(theme.scaffoldBackgroundColor, canvas);
      expect(theme.canvasColor, canvas);

      final standalone = _embossedSurfaceOf(find.text('Decoration'));
      final decoration = _expectSurface(tester, standalone, dark);
      expect(decoration.border, Border.all(color: border, width: 1));
      expect(decoration.borderRadius, radius);

      final cardSurface = _embossedSurfaceOf(find.text('Card'));
      final cardDecoration = _expectSurface(tester, cardSurface, dark);
      expect(cardDecoration.border, isNull);
      expect(cardDecoration.borderRadius, radius);
      final card = tester.widget<Card>(find.byType(Card));
      final shape = card.shape! as RoundedRectangleBorder;
      expect(shape.side, BorderSide(color: border, width: 1));

      if (dark) {
        final palette = theme.extension<AppPalette>()!;
        final gradient = decoration.gradient! as LinearGradient;
        final foregrounds = {
          'primary text': palette.text,
          'secondary text': palette.textSecondary,
          'claimed or active': palette.primary,
          'found or success': palette.success,
          'lost or warning': palette.labelLost,
          'rejected or error': palette.danger,
          'closed or withdrawn': palette.neutral,
        };
        for (final background in gradient.colors) {
          for (final entry in foregrounds.entries) {
            _expectTextContrast(
              entry.value,
              background,
              '${entry.key} on $background',
            );
          }
        }
      }
    });

    testWidgets(
      '$name Home and Search render embossed surfaces and report labels',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = ApiClient();
        addTearDown(() => api.dio.close());
        api.dio.interceptors.clear();
        api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
          final (id, title) = switch (request.path) {
            '/lost-reports' => ('lost', 'Dompet kulit'),
            '/found-reports' => ('found', 'Payung lipat'),
            _ => throw StateError('Unexpected request: ${request.path}'),
          };
          handler.resolve(
            Response(
              requestOptions: request,
              data: {
                'data': [
                  {
                    'id': id,
                    'title': title,
                    'location_name': 'Gedung Teknik Elektro',
                    'created_at': '2026-11-28T00:00:00Z',
                    'lost_date': '2026-11-28T00:00:00Z',
                    'found_date': '2026-11-28T00:00:00Z',
                    'status': 'pending',
                  },
                ],
              },
            ),
          );
        });
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: api),
              ChangeNotifierProvider(create: (_) => AuthProvider(api)),
            ],
            child: MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) => HomeScreen(
                  onOpenSearch: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(builder: (_) => const SearchScreen()),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final text in [
          'Cari barang...',
          'Terbaru',
          'Dompet kulit',
          'Payung lipat',
        ]) {
          final surface = _embossedSurfaceOf(find.text(text));
          final decoration = _expectSurface(tester, surface, dark);
          expect(decoration.border, isNull);
          final material = find.descendant(
            of: surface,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material && widget.shape is RoundedRectangleBorder,
            ),
          );
          final shape =
              tester.widget<Material>(material).shape!
                  as RoundedRectangleBorder;
          expect(shape.side, BorderSide(color: border, width: 1));
        }
        for (final (title, label, isLost) in [
          ('Dompet kulit', 'Hilang', true),
          ('Payung lipat', 'Ditemukan', false),
        ]) {
          final card = find.widgetWithText(FeedReportCard, title);
          _expectCardLabel(
            tester,
            find.descendant(of: card, matching: find.text(label)),
            _kindColor(dark, isLost),
          );
        }

        await tester.tap(find.text('Cari barang...'));
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        final searchSurface = _embossedSurfaceOf(field);
        expect(_expectSurface(tester, searchSurface, dark).border, isNull);
        expect(tester.getRect(searchSurface), tester.getRect(field));
        final input = tester.widget<InputDecorator>(
          find.byType(InputDecorator),
        );
        final primary = Color(dark ? 0xFFF5C400 : 0xFF111111);
        for (final (outline, color, width) in [
          (input.decoration.enabledBorder, border, 1.0),
          (input.decoration.focusedBorder, primary, 1.5),
          (
            input.decoration.errorBorder,
            AppColors.of(tester.element(field)).danger,
            1.5,
          ),
        ]) {
          expect(outline, isA<OutlineInputBorder>());
          expect(outline!.borderSide, BorderSide(color: color, width: width));
        }
        expect(input.isFocused, isFalse);
        await tester.enterText(field, 'barang');
        await tester.pumpAndSettle();
        expect(
          tester.widget<InputDecorator>(find.byType(InputDecorator)).isFocused,
          isTrue,
        );
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.byType(ReportCard), findsNWidgets(2));
        _expectCardLabel(
          tester,
          find.text('KEHILANGAN'),
          _kindColor(dark, true),
        );
        _expectCardLabel(
          tester,
          find.text('MENEMUKAN'),
          _kindColor(dark, false),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('$name featured and chat kind badges have contrasting labels', (
      tester,
    ) async {
      for (final isLost in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Column(
                children: [
                  FeedReportCard(
                    title: 'Laporan pilihan',
                    isLost: isLost,
                    featured: true,
                    createdAt: DateTime(2026, 11, 28),
                    onTap: () {},
                  ),
                  ChatReportReferenceCard(
                    reference: ConversationReport(
                      id: 'report',
                      isLost: isLost,
                      title: 'Referensi Chat',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final card in [
          find.byType(FeedReportCard),
          find.byType(ChatReportReferenceCard),
        ]) {
          final label = find.descendant(
            of: card,
            matching: find.text(isLost ? 'Hilang' : 'Ditemukan'),
          );
          final badge = find.ancestor(
            of: label,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.decoration is BoxDecoration &&
                  (widget.decoration as BoxDecoration).borderRadius ==
                      BorderRadius.circular(999),
            ),
          );
          final background =
              (tester.widget<Container>(badge).decoration as BoxDecoration)
                  .color!;
          final foreground = tester.widget<Text>(label).style!.color!;
          expect(foreground, _kindColor(dark, isLost));
          final surface = _embossedSurfaceOf(label);
          final decoration =
              tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
          final gradient = decoration.gradient as LinearGradient?;
          for (final stop in gradient?.colors ?? [decoration.color!]) {
            _expectTextContrast(
              foreground,
              Color.alphaBlend(background, stop),
              'report kind on badge tint over $stop',
            );
          }
        }
      }
    });

    test('$name theme text and status pairs meet the WCAG AA threshold', () {
      final palette = theme.extension<AppPalette>()!;
      final pairs = [
        ('text on canvas', palette.text, palette.bg),
        ('text on surface', palette.text, palette.surface),
        ('secondary text on canvas', palette.textSecondary, palette.bg),
        ('secondary text on surface', palette.textSecondary, palette.surface),
        ('onPrimary on primary', palette.onPrimary, palette.primary),
        ('success on successSoft', palette.success, palette.successSoft),
        ('warning on warningSoft', palette.warning, palette.warningSoft),
        ('lost label on warningSoft', palette.labelLost, palette.warningSoft),
        ('lost label on surface', palette.labelLost, palette.surface),
        ('danger on dangerSoft', palette.danger, palette.dangerSoft),
        ('neutral on neutralSoft', palette.neutral, palette.neutralSoft),
      ];
      for (final (label, foreground, background) in pairs) {
        _expectTextContrast(foreground, background, label);
      }
    });
  }

  testWidgets('Dark status badges meet AA over both card stops', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: AppSurfaceCard(
            child: Wrap(
              children: [
                for (final status in AppColors.reportStatusLabels.keys)
                  StatusBadge(status: status),
                for (final status in AppColors.claimStatusLabels.keys)
                  StatusBadge(status: status, kind: StatusKind.claim),
              ],
            ),
          ),
        ),
      ),
    );

    final surface = _embossedSurfaceOf(find.byType(StatusBadge).first);
    final decoration = _expectSurface(tester, surface, true);
    final gradient = decoration.gradient! as LinearGradient;
    final badges = find.byType(StatusBadge);
    expect(badges, findsNWidgets(9));
    for (var index = 0; index < 9; index++) {
      final badge = badges.at(index);
      final container = tester.widget<AnimatedContainer>(
        find.descendant(of: badge, matching: find.byType(AnimatedContainer)),
      );
      final tint = (container.decoration! as BoxDecoration).color!;
      final label = tester.widget<Text>(
        find.descendant(of: badge, matching: find.byType(Text)),
      );
      for (final stop in gradient.colors) {
        _expectTextContrast(
          label.style!.color!,
          Color.alphaBlend(tint, stop),
          '${label.data} on its badge tint over $stop',
        );
      }
    }
  });

  testWidgets('Settings changes the app theme and System follows the OS', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(CampusLostFoundApp(apiClient: _PendingAuthApi()));
    unawaited(
      navigatorKey.currentState!.pushAndRemoveUntil<void>(
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
        (_) => false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();

    final settings = find.byType(SettingsScreen);
    void expectTheme(ThemeMode mode, Color canvas) {
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        mode,
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        canvas,
      );
      final context = tester.element(settings);
      expect(Theme.of(context).scaffoldBackgroundColor, canvas);
      expect(AppColors.of(context).bg, canvas);
    }

    Future<void> select(String label, ThemeMode previous) async {
      await tester.tap(find.text('Tema Aplikasi'));
      await tester.pumpAndSettle();
      final dialog = find.byType(SimpleDialog);
      expect(
        tester
            .widget<RadioGroup<ThemeMode>>(find.byType(RadioGroup<ThemeMode>))
            .groupValue,
        previous,
      );
      await tester.tap(find.descendant(of: dialog, matching: find.text(label)));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
    }

    const lightCanvas = Color(0xFFF4F5F7);
    const darkCanvas = Color(0xFF0A0A0A);
    expectTheme(ThemeMode.system, darkCanvas);
    expect(find.text('Sistem'), findsOneWidget);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expectTheme(ThemeMode.system, lightCanvas);

    await select('Gelap', ThemeMode.system);
    expectTheme(ThemeMode.dark, darkCanvas);
    final settingsContext = tester.element(settings);
    await settingsContext.read<ThemeController>().setMode(ThemeMode.dark);
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final reloaded = ThemeController(await ThemeController.loadMode());
    addTearDown(reloaded.dispose);
    expect(reloaded.mode, ThemeMode.dark);

    platform.platformBrightnessTestValue = Brightness.dark;
    await select('Terang', ThemeMode.dark);
    expectTheme(ThemeMode.light, lightCanvas);
    await select('Sistem', ThemeMode.light);
    expectTheme(ThemeMode.system, darkCanvas);
  });

  test('missing or unrecognized preferences select System', () async {
    for (final initialValues in <Map<String, Object>>[
      {},
      {'app_theme_mode': ''},
      {'app_theme_mode': 'unknown'},
      {'app_theme_mode': 1},
    ]) {
      SharedPreferences.setMockInitialValues(initialValues);
      expect(await ThemeController.loadMode(), ThemeMode.system);
    }
  });

  test('consecutive selections persist in selection order', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = ThemeController();
    addTearDown(controller.dispose);
    final first = controller.setMode(ThemeMode.dark);
    final last = controller.setMode(ThemeMode.light);
    expect(controller.mode, ThemeMode.light);
    await Future.wait([first, last]);
    await (await SharedPreferences.getInstance()).reload();
    final reloaded = ThemeController(await ThemeController.loadMode());
    addTearDown(reloaded.dispose);
    expect(reloaded.mode, ThemeMode.light);
  });

  testWidgets('Dark buttons use 12 dp corners and contrasting primary ink', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Column(
            children: [
              LoadingButton(text: 'Simpan', onPressed: () {}),
              OutlinedButton(onPressed: () {}, child: const Text('Ubah')),
              FilledButton(onPressed: () {}, child: const Text('Kirim')),
              TextButton(onPressed: () {}, child: const Text('Batal')),
            ],
          ),
        ),
      ),
    );
    final palette = AppColors.of(tester.element(find.byType(LoadingButton)));
    expect(palette.primary, const Color(0xFFF5C400));
    expect(palette.onPrimary, const Color(0xFF111111));
    for (final label in ['Simpan', 'Ubah', 'Kirim', 'Batal']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      );
      final buttonSurface = find.descendant(
        of: button,
        matching: find.byType(Material),
      );
      final material = tester.widget<Material>(buttonSurface);
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(12));
      if (label == 'Simpan' || label == 'Kirim') {
        expect(material.color, palette.primary);
        expect(material.textStyle?.color, palette.onPrimary);
      }
    }
    expect(
      AppTheme
          .lightTheme
          .appBarTheme
          .systemOverlayStyle
          ?.statusBarIconBrightness,
      Brightness.dark,
    );
    expect(
      AppTheme
          .darkTheme
          .appBarTheme
          .systemOverlayStyle
          ?.statusBarIconBrightness,
      Brightness.light,
    );
  });
}
