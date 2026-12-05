import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/main.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';
import 'package:campus_lostfound_mobile/services/theme_controller.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PendingAuthApi extends ApiClient {
  final _authentication = Completer<bool>();

  @override
  Future<bool> isAuthenticated() => _authentication.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
