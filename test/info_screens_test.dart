import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/screens/profil/info_screens.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';

const _logoAsset = 'assets/images/logo/lostfound-icon.png';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool disableAnimations = false,
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: child,
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Memastikan header mengikuti gaya `settings_screen.dart`.
void _expectCreamHeader(WidgetTester tester, String title) {
  final appBar = tester.widget<AppBar>(find.byType(AppBar));
  expect(appBar.backgroundColor, AppColors.bg);
  expect(appBar.elevation, 0);
  expect(appBar.scrolledUnderElevation, 0);
  expect(appBar.titleSpacing, 0);

  final titleText = tester.widget<Text>(find.text(title));
  expect(titleText.style?.color, AppColors.text);
  expect(titleText.style?.fontSize, 22);
  expect(titleText.style?.fontWeight, FontWeight.bold);

  final backIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_back));
  expect(backIcon.color, AppColors.text);
}

void main() {
  setUpAll(() async {
    final text = FontLoader('Plus Jakarta Sans');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      text.addFont(
        rootBundle.load('assets/images/google_fonts/PlusJakartaSans-$weight.ttf'),
      );
    }
    await text.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  testWidgets('InfoPageScreen memakai header krem, judul gelap 22 bold', (
    tester,
  ) async {
    await _pump(
      tester,
      const InfoPageScreen(title: 'Dokumen Uji', content: Text('konten uji')),
    );

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.bg);
    _expectCreamHeader(tester, 'Dokumen Uji');
  });

  testWidgets('Keempat halaman info merender header krem AppColors.bg', (
    tester,
  ) async {
    final pages = <String, Widget>{
      'Bantuan & FAQ': const HelpScreen(),
      'Tentang Aplikasi': const AboutScreen(),
      'Kebijakan Privasi': const InfoPageScreen(
        title: 'Kebijakan Privasi',
        content: PrivacyPolicyText(),
      ),
      'Syarat & Ketentuan': const InfoPageScreen(
        title: 'Syarat & Ketentuan',
        content: TermsText(),
      ),
    };

    for (final entry in pages.entries) {
      await _pump(tester, entry.value);
      _expectCreamHeader(tester, entry.key);
    }
  });

  testWidgets('AboutScreen menampilkan logo aset, bukan ikon search', (
    tester,
  ) async {
    await _pump(tester, const AboutScreen());

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(1));
    final logo = images.single;
    expect(logo.image, isA<AssetImage>());
    expect((logo.image as AssetImage).assetName, _logoAsset);
    expect(logo.width, 72);
    expect(logo.height, 72);
    expect(logo.semanticLabel, 'Logo Lost&Found');
    expect(find.text('Lost&Found'), findsOneWidget);

    expect(find.byIcon(Icons.search), findsNothing);
    expect(find.byIcon(Icons.search_rounded), findsNothing);
  });

  testWidgets('Bantuan menyebut Lost&Found pada pesan kontak', (tester) async {
    await _pump(tester, const HelpScreen());
    expect(
      find.text(
        'Masih ada kendala? Silakan hubungi pengelola aplikasi Lost&Found.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('AboutScreen langsung skala 1 saat disableAnimations aktif', (
    tester,
  ) async {
    await _pump(
      tester,
      const AboutScreen(),
      disableAnimations: true,
      settle: false,
    );

    final logoTransform = tester
        .element(find.byType(Image))
        .findAncestorWidgetOfExactType<Transform>()!;
    expect(logoTransform.transform.entry(0, 0), 1);
  });

  testWidgets('AboutScreen menganimasikan skala logo dari 0.75 ke 1', (
    tester,
  ) async {
    double logoScale() => tester
        .element(find.byType(Image))
        .findAncestorWidgetOfExactType<Transform>()!
        .transform
        .entry(0, 0);

    await _pump(tester, const AboutScreen(), settle: false);
    expect(logoScale(), 0.75);

    await tester.pump(const Duration(milliseconds: 180));
    expect(logoScale(), greaterThan(0.75));

    await tester.pumpAndSettle();
    expect(logoScale(), 1);
  });

  testWidgets('Tombol kembali InfoPageScreen menjalankan Navigator.pop', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const InfoPageScreen(
                    title: 'Halaman Uji',
                    content: Text('isi halaman'),
                  ),
                ),
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Halaman Uji'), findsOneWidget);
    expect(find.byType(InfoPageScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.byType(InfoPageScreen), findsNothing);
    expect(find.text('Halaman Uji'), findsNothing);
    expect(find.text('Buka'), findsOneWidget);
  });
}
