import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/main.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';
import 'package:campus_lostfound_mobile/services/theme_controller.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Future<void> _expectDarkWordmarkTransparency(ui.Picture picture) async {
  const width = 2150;
  const height = 432;
  final palette = AppTheme.darkTheme.extension<AppPalette>()!;
  for (final (background, expected) in [
    (palette.bg, 0x0A0A0AFF),
    (palette.surface, 0x141414FF),
  ]) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawColor(background, BlendMode.src)
      ..drawPicture(picture);
    final composite = recorder.endRecording();
    addTearDown(composite.dispose);
    final image = await composite.toImage(width, height);
    addTearDown(image.dispose);
    final pixels = (await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!;
    int rgbaAt(int x, int y) => pixels.getUint32(4 * (y * width + x));

    // Raster coordinates use the viewBox origin (0, 68) as their top left.
    expect(rgbaAt(4, 4), expected, reason: 'background shows through the logo');
    expect(rgbaAt(145, 120), 0xFFFFFFFF, reason: 'white L stem');
    expect(rgbaAt(94, 382), 0xF5C400FF, reason: 'yellow ornament endpoint');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (name, theme, assetName) in [
    ('Light', AppTheme.lightTheme, 'lostfound-logo-simple.svg'),
    ('Dark', AppTheme.darkTheme, 'lostfound-logo-dark-simple.svg'),
  ]) {
    testWidgets('$name theme renders the official wordmark', (tester) async {
      final svg = find.byType(SvgPicture);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(body: Center(child: AppLogo())),
          ),
        );
        final loader = tester.widget<SvgPicture>(svg).bytesLoader;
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
        if (theme.brightness == Brightness.dark) {
          await _expectDarkWordmarkTransparency(picture.picture);
          final asset = loader as SvgAssetLoader;
          final bundle = asset.assetBundle ?? DefaultAssetBundle.of(context);
          final source = await bundle.loadString(asset.assetName);
          expect(
            source,
            isNot(
              contains(
                '<rect x="0" y="68" width="2150" height="432" fill="#111111"/>',
              ),
            ),
          );
        }
      });
      await tester.pumpAndSettle();

      final renderedLogo = find.descendant(
        of: svg,
        matching: find.byType(FittedBox),
      );
      expect(renderedLogo, findsOneWidget);
      final size = tester.getSize(svg);
      expect(size.width, closeTo(180, 0.1));
      expect(size.height, closeTo(180 * 65.5 / 326, 0.1));
      expect(tester.takeException(), isNull);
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
