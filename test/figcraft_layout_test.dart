import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/screens/laporan/found_report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/lost_report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_screen.dart';
import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_form_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/edit_profile_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/info_screens.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';
import 'package:campus_lostfound_mobile/services/theme_controller.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';
import 'package:campus_lostfound_mobile/widgets/app_surface.dart';
import 'package:campus_lostfound_mobile/widgets/chat_report_reference.dart';
import 'package:campus_lostfound_mobile/widgets/home_profile_avatar.dart';
import 'package:campus_lostfound_mobile/widgets/quick_reply_chips.dart';

import 'support/fake_http_client_adapter.dart';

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
    TargetPlatform? platform,
    double scale = 1,
    ApiClient? apiClient,
    User? user,
    bool disableAnimations = false,
    bool settle = true,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          Provider<ApiClient>(create: (_) => apiClient ?? ApiClient()),
          ChangeNotifierProvider(
            create: (_) {
              final auth = AuthProvider(apiClient ?? ApiClient());
              if (user != null) auth.updateUser(user);
              return auth;
            },
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme.copyWith(platform: platform),
          darkTheme: AppTheme.darkTheme.copyWith(platform: platform),
          themeMode: themeMode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: disableAnimations,
              padding: const EdgeInsets.only(bottom: 34),
            ),
            child: child!,
          ),
          home: RepaintBoundary(key: const ValueKey('capture'), child: child),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  const motionViewport = Size(390, 844);

  double revealOpacity(WidgetTester tester, Finder child) {
    final opacity = find.ancestor(of: child, matching: find.byType(Opacity));
    return tester.widget<Opacity>(opacity).opacity;
  }

  final motionUser = User(
    id: 'motion-user',
    name: 'Mahasiswa Polines',
    email: 'demo4@example.test',
    whatsapp: '081000000001',
  );

  test('AppTheme registers the platform page transitions', () {
    final builders = AppTheme.lightTheme.pageTransitionsTheme.builders;
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.fuchsia,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      expect(builders[platform], isA<ZoomPageTransitionsBuilder>());
    }
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      expect(builders[platform], isA<CupertinoPageTransitionsBuilder>());
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Page transition keeps reduced-motion content in place on $platform',
      (tester) async {
        const destination = ValueKey('destination');
        await pump(
          tester,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const Scaffold(
                      body: SizedBox(key: destination, width: 80, height: 80),
                    ),
                  ),
                ),
                child: const Text('Buka halaman'),
              ),
            ),
          ),
          motionViewport,
          disableAnimations: true,
          platform: platform,
        );
        await tester.tap(find.text('Buka halaman'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final duringPush = tester.getRect(find.byKey(destination));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(destination)), duringPush);
      },
    );
  }

  testWidgets('Report image fades in when its first frame arrives', (
    tester,
  ) async {
    var frameLoaded = false;
    late StateSetter setFrame;
    const photo = SizedBox(width: 40, height: 40);
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          setFrame = setState;
          return fadeInReportPhoto(
            context,
            photo,
            frameLoaded ? 0 : null,
            false,
          );
        },
      ),
      motionViewport,
    );

    final fade = find.byType(FadeTransition);
    final reportFade = find.descendant(
      of: find.byType(AnimatedOpacity),
      matching: fade,
    );
    double opacity() => tester.widget<FadeTransition>(reportFade).opacity.value;
    expect(opacity(), 0);
    setFrame(() => frameLoaded = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(), 1);

    final context = tester.element(find.byType(AnimatedOpacity));
    expect(fadeInReportPhoto(context, photo, 0, true), same(photo));
  });

  for (final disabled in [false, true]) {
    testWidgets('Info screens reveal their content, reduced motion=$disabled', (
      tester,
    ) async {
      await pump(
        tester,
        const HelpScreen(),
        motionViewport,
        disableAnimations: disabled,
        settle: false,
      );
      final heading = find.text('Bantuan');
      final banner = find.textContaining('Masih ada kendala?');
      final reveals = tester.widgetList<Reveal>(find.byType(Reveal));
      expect(reveals.map((reveal) => reveal.delay.inMilliseconds), [
        0,
        40,
        80,
        120,
        160,
        200,
      ]);
      await tester.pump(const Duration(milliseconds: 100));
      expect(revealOpacity(tester, heading), disabled ? 1 : greaterThan(0));
      expect(revealOpacity(tester, banner), disabled ? 1 : 0);
      await tester.pumpAndSettle();
      expect(revealOpacity(tester, banner), 1);

      await pump(
        tester,
        const AboutScreen(),
        motionViewport,
        disableAnimations: disabled,
        settle: false,
      );
      final logo = find.byType(Image);
      final title = find.text('Lost&Found');
      final description = find.textContaining('Aplikasi pelaporan');
      double logoScale() => tester
          .element(logo)
          .findAncestorWidgetOfExactType<Transform>()!
          .transform
          .entry(0, 0);
      expect(logoScale(), disabled ? 1 : 0.75);
      await tester.pump(const Duration(milliseconds: 100));
      expect(revealOpacity(tester, title), disabled ? 1 : greaterThan(0));
      expect(revealOpacity(tester, description), disabled ? 1 : 0);
      await tester.pumpAndSettle();
      expect(logoScale(), 1);
      expect(revealOpacity(tester, description), 1);

      await pump(
        tester,
        const InfoPageScreen(
          title: 'Dokumen',
          content: Column(children: [PrivacyPolicyText(), TermsText()]),
        ),
        motionViewport,
        disableAnimations: disabled,
        settle: false,
      );
      for (final body in [PrivacyPolicyText.body, TermsText.body]) {
        expect(revealOpacity(tester, find.text(body)), disabled ? 1 : 0);
      }
      await tester.pumpAndSettle();
      for (final body in [PrivacyPolicyText.body, TermsText.body]) {
        expect(revealOpacity(tester, find.text(body)), 1);
      }
    });

    testWidgets(
      'Chat widgets animate and remain tappable, reduced motion=$disabled',
      (tester) async {
        var opened = 0;
        String? selected;
        await pump(
          tester,
          Scaffold(
            body: Column(
              children: [
                ChatReportReferenceCard(
                  reference: const ConversationReport(
                    id: 'report',
                    isLost: true,
                    title: 'Dompet',
                  ),
                  onTap: () => opened++,
                ),
                QuickReplyChips(
                  templates: kQuickReplyTemplates,
                  onSelected: (template) => selected = template,
                ),
              ],
            ),
          ),
          motionViewport,
          disableAnimations: disabled,
          settle: false,
        );

        final first = find.text(kQuickReplyTemplates.first);
        final second = find.text(kQuickReplyTemplates[1]);
        final card = find.byType(ChatReportReferenceCard);
        final title = find.text('Dompet');
        expect(revealOpacity(tester, title), disabled ? 1 : 0);
        await tester.pump(const Duration(milliseconds: 20));
        expect(revealOpacity(tester, first), disabled ? 1 : greaterThan(0));
        expect(revealOpacity(tester, second), disabled ? 1 : 0);
        await tester.tap(first);
        expect(selected, kQuickReplyTemplates.first);
        await tester.pumpAndSettle();
        expect(revealOpacity(tester, second), 1);

        final scale = find.descendant(
          of: card,
          matching: find.byType(AnimatedScale),
        );
        final slide = find.descendant(
          of: card,
          matching: find.byType(AnimatedSlide),
        );
        final finger = await tester.startGesture(tester.getCenter(title));
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(tester.widget<AnimatedScale>(scale).scale, disabled ? 1 : 0.985);
        expect(
          tester.widget<AnimatedSlide>(slide).offset,
          disabled ? Offset.zero : const Offset(0.15, 0),
        );
        await finger.up();
        await tester.pumpAndSettle();
        expect(opened, 1);
        expect(tester.widget<AnimatedScale>(scale).scale, 1);
        expect(tester.widget<AnimatedSlide>(slide).offset, Offset.zero);
      },
    );
  }

  for (final disabled in [false, true]) {
    testWidgets(
      'Home error banner reveals after a failed request, reduced motion=$disabled',
      (tester) async {
        final pending = Completer<void>();
        final api = ApiClient();
        api.dio.interceptors.clear();
        api.dio.httpClientAdapter = FakeHttpClientAdapter((
          request,
          handler,
        ) async {
          if (request.path == '/lost-reports') {
            await pending.future;
            handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.connectionError,
              ),
            );
            return;
          }
          handler.resolve(
            Response(requestOptions: request, data: {'data': []}),
          );
        });

        await pump(
          tester,
          const HomeScreen(),
          motionViewport,
          apiClient: api,
          disableAnimations: disabled,
          settle: false,
        );
        final banner = find.textContaining(
          'menampilkan data yang berhasil dimuat',
        );
        expect(banner, findsNothing);
        pending.complete();
        for (var frame = 0; frame < 10 && banner.evaluate().isEmpty; frame++) {
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(banner, findsOneWidget);
        expect(revealOpacity(tester, banner), disabled ? 1 : 0);
        await tester.pumpAndSettle();
        expect(revealOpacity(tester, banner), 1);
      },
    );

    for (final (screen, first, last) in <(Widget, Finder, Finder)>[
      (
        const AuthScreen(),
        find.text('Masuk'),
        find.text('Masuk dengan Google'),
      ),
      (
        const EditProfileScreen(),
        find.byType(InitialsAvatar),
        find.text('Tampilkan nomor WhatsApp'),
      ),
      (const SettingsScreen(), find.text('TAMPILAN'), find.text('LAINNYA')),
    ]) {
      testWidgets(
        '${screen.runtimeType} staggers sections with reduced motion=$disabled',
        (tester) async {
          await pump(
            tester,
            screen,
            motionViewport,
            user: motionUser,
            disableAnimations: disabled,
            settle: false,
          );

          expect(revealOpacity(tester, first), disabled ? 1 : 0);
          expect(revealOpacity(tester, last), disabled ? 1 : 0);
          await tester.pump(const Duration(milliseconds: 100));
          expect(revealOpacity(tester, first), disabled ? 1 : greaterThan(0));
          expect(revealOpacity(tester, last), disabled ? 1 : 0);
          await tester.pumpAndSettle();

          expect(revealOpacity(tester, first), 1);
          expect(revealOpacity(tester, last), 1);
          if (screen is AuthScreen) {
            final switchers = find.descendant(
              of: find.byType(ElevatedButton),
              matching: find.byType(AnimatedSwitcher),
            );
            expect(switchers, findsNWidgets(2));
            expect(
              tester
                  .widgetList<AnimatedSwitcher>(switchers)
                  .map((w) => w.duration.inMilliseconds),
              [disabled ? 0 : 160, disabled ? 0 : 160],
            );
            final pressScale = find.ancestor(
              of: last,
              matching: find.byType(AnimatedScale),
            );
            final finger = await tester.startGesture(tester.getCenter(last));
            await tester.pump();
            expect(
              tester.widget<AnimatedScale>(pressScale).scale,
              disabled ? 1 : 0.98,
            );
            await finger.cancel();
            await tester.pumpAndSettle();
            expect(tester.widget<AnimatedScale>(pressScale).scale, 1);
          }
          expect(tester.takeException(), isNull);
        },
        skip:
            screen is AuthScreen &&
            const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID').isEmpty,
      );
    }

    testWidgets('Settings responds to a press with reduced motion=$disabled', (
      tester,
    ) async {
      await pump(
        tester,
        const SettingsScreen(),
        motionViewport,
        user: motionUser,
        disableAnimations: disabled,
      );

      final privacy = find.widgetWithText(ListTile, 'Kebijakan Privasi');
      final scale = find.ancestor(
        of: privacy,
        matching: find.byType(AnimatedScale),
      );
      final slide = find.descendant(
        of: privacy,
        matching: find.byType(AnimatedSlide),
      );
      final finger = await tester.startGesture(tester.getCenter(privacy));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scale).scale, disabled ? 1 : 0.985);
      expect(
        tester.widget<AnimatedSlide>(slide).offset,
        disabled ? Offset.zero : const Offset(0.15, 0),
      );
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(scale).scale, 1);
      expect(tester.widget<AnimatedSlide>(slide).offset, Offset.zero);

      await tester.tap(privacy);
      await tester.pumpAndSettle();
      expect(find.byType(InfoPageScreen), findsOneWidget);
    });

    testWidgets('LoadingButton switches state with reduced motion=$disabled', (
      tester,
    ) async {
      final loading = ValueNotifier(false);
      addTearDown(loading.dispose);
      await pump(
        tester,
        Scaffold(
          body: Center(
            child: ValueListenableBuilder(
              valueListenable: loading,
              builder: (_, isLoading, _) => LoadingButton(
                text: 'Simpan',
                isLoading: isLoading,
                onPressed: () => loading.value = true,
              ),
            ),
          ),
        ),
        motionViewport,
        disableAnimations: disabled,
      );

      final button = find.byType(ElevatedButton);
      final finger = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        disabled ? 1 : 0.98,
      );
      await finger.up();
      await tester.pump();
      expect(find.text('Simpan'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);

      loading.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Simpan'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);
    });
  }

  for (final disabled in [false, true]) {
    testWidgets('EmptyState finishes with reduced motion=$disabled', (
      tester,
    ) async {
      await pump(
        tester,
        const Scaffold(
          body: EmptyState(icon: Icons.inbox_outlined, title: 'Belum ada data'),
        ),
        motionViewport,
        disableAnimations: disabled,
        settle: false,
      );
      final opacity = find.descendant(
        of: find.byType(EmptyState),
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(opacity).opacity, disabled ? 1 : 0);
      final iconStart = tester.getTopLeft(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(opacity).opacity, 1);
      final iconEnd = tester.getTopLeft(find.byIcon(Icons.inbox_outlined));
      expect(iconEnd.dy, disabled ? iconStart.dy : lessThan(iconStart.dy));
    });

    testWidgets(
      'Report form slides the pill and time field, reduced=$disabled',
      (tester) async {
        await pump(
          tester,
          const ReportFormScreen(),
          motionViewport,
          disableAnimations: disabled,
        );
        final pill = find.byType(FractionallySizedBox);
        final start = tester.getCenter(pill).dx;
        final time = find.byIcon(Icons.access_time);
        expect(time, findsNothing);
        await tester.tap(find.text('Ditemukan'));
        await tester.pump();
        final switched = tester.getCenter(pill).dx;
        expect(switched, disabled ? greaterThan(start) : closeTo(start, 0.01));
        await tester.pumpAndSettle();
        expect(tester.getCenter(pill).dx, greaterThan(start));
        expect(time, findsOneWidget);
        await tester.tap(find.text('Hilang'));
        await tester.pumpAndSettle();
        expect(tester.getCenter(pill).dx, closeTo(start, 0.01));
        expect(time, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('ReportCard presses, releases and exposes its thumbnail hero', (
    tester,
  ) async {
    var tapped = false;
    await pump(
      tester,
      Scaffold(
        body: ReportCard(
          title: 'Tas hitam',
          isLost: true,
          status: 'pending',
          heroTag: 'report-photo-lost-1',
          onTap: () => tapped = true,
        ),
      ),
      motionViewport,
    );

    final scale = find.descendant(
      of: find.byType(ReportCard),
      matching: find.byType(AnimatedScale),
    );
    expect(tester.widget<Hero>(find.byType(Hero)).tag, 'report-photo-lost-1');
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(Card)),
    );
    await tester.pump(const Duration(milliseconds: 110));
    expect(tester.widget<AnimatedScale>(scale).scale, 0.98);
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(scale).scale, 1);
    expect(tapped, isTrue);
  });

  testWidgets('Report form switches all three photo slots and removes one', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('report-photos-');
    final paths = [
      for (var i = 0; i < 3; i++)
        (File('${directory.path}/$i.png')
              ..writeAsBytesSync(img.encodePng(img.Image(width: 8, height: 8))))
            .path,
    ];
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(picker, (call) async {
      expect(call.method, 'pickMultiImage');
      return paths;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(picker, null);
      for (final path in paths) {
        File(path).deleteSync();
      }
      directory.deleteSync();
    });

    await pump(tester, const ReportFormScreen(), motionViewport);
    final gallery = find.text('Galeri');
    await tester.ensureVisible(gallery);
    await tester.tap(gallery);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hapus foto 1'), findsOneWidget);
    expect(find.byTooltip('Hapus foto 2'), findsOneWidget);
    expect(find.byTooltip('Hapus foto 3'), findsOneWidget);
    final remove = find.byTooltip('Hapus foto 2');
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hapus foto 3'), findsNothing);
    expect(find.byTooltip('Hapus foto 2'), findsOneWidget);
    final remainingFiles = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<FileImage>()
        .map((image) => image.file.path);
    expect(remainingFiles, [paths.first, paths.last]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile staggers its sections and menu press keeps working', (
    tester,
  ) async {
    await pump(
      tester,
      const ProfilScreen(),
      motionViewport,
      user: User(
        id: 'me',
        name: 'Pengguna Polines',
        email: 'test@example.test',
      ),
      settle: false,
    );
    final sections = find.descendant(
      of: find.byType(Reveal),
      matching: find.byType(Opacity),
    );
    await tester.pump(const Duration(milliseconds: 45));
    final opacity = tester.widgetList<Opacity>(sections).map((w) => w.opacity);
    expect(opacity, [greaterThan(0), 0, 0]);
    await tester.pumpAndSettle();
    expect(tester.widgetList<Opacity>(sections).map((w) => w.opacity), [
      1,
      1,
      1,
    ]);

    final tile = find.ancestor(
      of: find.text('Bantuan'),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(tile);
    final chevron = find.descendant(
      of: tile,
      matching: find.byIcon(Icons.chevron_right_rounded),
    );
    final rest = tester.getCenter(chevron).dx;
    final finger = await tester.startGesture(tester.getCenter(tile));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getCenter(chevron).dx, greaterThan(rest));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.byType(HelpScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Finder detailCard(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).borderRadius ==
              BorderRadius.circular(20),
    ),
  );

  for (final size in [const Size(390, 844), const Size(320, 640)]) {
    for (final scale in [1.0, 1.6]) {
      for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
          'Login readable at $size / $scale / $themeMode',
          (tester) async {
            await pump(
              tester,
              const AuthScreen(),
              size,
              scale: scale,
              themeMode: themeMode,
            );
            final logo = tester.getRect(find.byType(AppLogo));
            final width = size.width - 64;
            expect(logo.left, 32);
            expect(logo.right, size.width - 32);
            expect(logo.width, width);
            expect(logo.height, closeTo(width * 132 / 632, 0.1));
            expect(find.text('Masuk dengan Google'), findsOneWidget);
            await tester.ensureVisible(find.text('Masuk dengan Google'));
            expect(tester.takeException(), isNull);
            if (size.width == 390 &&
                scale == 1 &&
                themeMode == ThemeMode.light &&
                const bool.fromEnvironment('UI_SCREENSHOTS')) {
              await expectLater(
                find.byKey(const ValueKey('capture')),
                matchesGoldenFile('../build/ui-review/login.png'),
              );
            }
          },
          skip: const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID').isEmpty,
        );
      }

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
              category: '  ',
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
        expect(
          find.descendant(
            of: detailCard('Waktu Ditemukan'),
            matching: find.byType(Divider),
          ),
          findsNothing,
        );
        expect(find.text('Riwayat Status'), findsNothing);
        expect(find.text('Ajukan Claim'), findsOneWidget);
        final location = detailCard('Lokasi Penemuan');
        expect(
          find.descendant(
            of: location,
            matching: find.byIcon(Icons.location_on_outlined),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: location,
            matching: find.text('Lokasi tidak diketahui'),
          ),
          findsOneWidget,
        );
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

  for (final (size, scale, themeMode) in [
    (const Size(390, 844), 1.0, ThemeMode.light),
    (const Size(390, 844), 1.6, ThemeMode.light),
    (const Size(320, 640), 1.6, ThemeMode.light),
    (const Size(390, 844), 1.0, ThemeMode.dark),
  ]) {
    testWidgets('Home filter and card grid $size / $scale / $themeMode', (
      tester,
    ) async {
      Map<String, dynamic> report(
        String title,
        int day, {
        String? id,
        List<String> photos = const [],
      }) => {
        'id': id ?? '$day',
        'photo_urls': photos,
        'title': title,
        'created_at': '2026-11-${20 + day}T00:00:00Z',
        'location_name': 'Gedung Teknik Elektro',
        'status': 'pending',
      };

      final api = ApiClient();
      api.dio.interceptors.clear();
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        expect(request.queryParameters['status'], 'pending');
        final reports = switch (request.path) {
          '/lost-reports' => [report('Payung lipat', 1), report('Dompet', 3)],
          '/found-reports' => [
            report(
              'Kunci motor',
              2,
              id: '3',
              photos: [
                'https://example.test/first.jpg',
                'https://example.test/second.jpg',
              ],
            ),
          ],
          _ => throw StateError('Unexpected request: ${request.path}'),
        };
        handler.resolve(
          Response(requestOptions: request, data: {'data': reports}),
        );
      });
      var searchOpened = 0;
      await pump(
        tester,
        HomeScreen(onOpenSearch: () => searchOpened++),
        size,
        scale: scale,
        apiClient: api,
        themeMode: themeMode,
      );

      final dark = themeMode == ThemeMode.dark;
      final logo = tester.getRect(find.byType(AppLogo));
      final avatar = tester.getRect(find.byType(HomeProfileAvatar));
      expect(logo.width, 144);
      expect(logo.height, closeTo(144 * 132 / 632, 0.1));
      expect(logo.center.dy, closeTo(avatar.center.dy, 0.1));
      expect(logo.right, lessThan(avatar.left));
      final capsule = find.ancestor(
        of: find.widgetWithText(InkWell, 'Terbaru'),
        matching: find.byType(AppSurface),
      );
      Finder tabFor(String label) => find.descendant(
        of: capsule,
        matching: find.widgetWithText(InkWell, label),
      );
      expect(capsule, findsOneWidget);
      final capsuleMaterial = tester.widget<Material>(
        find.descendant(
          of: capsule,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Material && widget.shape is RoundedRectangleBorder,
          ),
        ),
      );
      final shape = capsuleMaterial.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(999));
      expect(
        shape.side.color,
        dark ? const Color(0xFF34343B) : AppColors.border,
      );

      final tabsRect = tester.getRect(capsule);
      final searchBar = find.ancestor(
        of: find.text('Cari barang...'),
        matching: find.byType(AppSurface),
      );
      final searchRect = tester.getRect(searchBar);
      expect(tabsRect.width, closeTo(size.width - 48, 0.01));
      expect(tabsRect.left, closeTo(24, 0.01));
      expect(tabsRect.left, closeTo(searchRect.left, 0.01));
      expect(tabsRect.right, closeTo(searchRect.right, 0.01));
      expect(tabsRect.height, inInclusiveRange(40, 44));
      expect(tabsRect.height, lessThan(searchRect.height));
      final finger = await tester.startGesture(searchRect.center);
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 120));
      expect(
        tester.getRect(searchBar).width,
        closeTo(searchRect.width * 0.985, 0.01),
      );
      await finger.up();
      await tester.pumpAndSettle();
      expect(searchOpened, 1);
      expect(tester.getRect(searchBar), searchRect);

      const capsuleInset = 4;
      const tabGap = 4;
      final tabWidth = (tabsRect.width - 2 * capsuleInset - 2 * tabGap) / 3;

      final pill = find.descendant(
        of: find.descendant(of: capsule, matching: find.byType(AnimatedAlign)),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  AppColors.accentYellow,
        ),
      );
      expect(pill, findsOneWidget);
      expect(
        (tester.widget<DecoratedBox>(pill).decoration as BoxDecoration)
            .borderRadius,
        BorderRadius.circular(999),
      );

      void expectTab(String label, {required bool selected}) {
        final tab = tabFor(label);
        final text = find.descendant(of: tab, matching: find.text(label));
        final style = tester.widget<Text>(text).style!;
        final inactiveColor = dark ? const Color(0xFFD4D4D4) : AppColors.text;
        expect(style.color, selected ? const Color(0xFF111111) : inactiveColor);
        expect(style.fontWeight, selected ? FontWeight.bold : FontWeight.w500);
        final target = tester.getRect(tab);
        expect(
          tester.getRect(pill).left,
          selected
              ? closeTo(target.left, 0.01)
              : isNot(closeTo(target.left, 0.01)),
        );
        if (selected) {
          expect(tester.getRect(pill).top, closeTo(target.top, 0.01));
          expect(tester.getRect(pill).width, closeTo(target.width, 0.01));
          expect(tester.getRect(pill).height, target.height);
        }
        final labelRect = tester.getRect(text);
        expect(target.width, closeTo(tabWidth, 0.01));
        expect(labelRect.center.dx, closeTo(target.center.dx, 0.01));
        expect(labelRect.center.dy, closeTo(target.center.dy, 0.01));
        expect(labelRect.intersect(target), labelRect);
        expect(
          tester.getSemantics(tab),
          isSemantics(
            label: label,
            isButton: true,
            hasSelectedState: true,
            isSelected: selected,
            hasTapAction: true,
          ),
        );
      }

      expectTab('Terbaru', selected: true);
      expectTab('Hilang', selected: false);
      expectTab('Ditemukan', selected: false);
      expect(tester.takeException(), isNull);

      if (!dark &&
          (size.width == 320 || scale == 1) &&
          const bool.fromEnvironment('UI_SCREENSHOTS')) {
        await expectLater(
          find.byKey(const ValueKey('capture')),
          matchesGoldenFile(
            '../build/ui-review/home-${size.width.toInt()}.png',
          ),
        );
      }

      final cards = find.byType(FeedReportCard);
      final feed = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      Future<void> scrollToCard(String title) async {
        await tester.scrollUntilVisible(find.text(title), 80, scrollable: feed);
        await tester.pumpAndSettle();
      }

      await scrollToCard('Payung lipat');
      final allCards = tester.widgetList<FeedReportCard>(cards);
      expect(allCards.map((card) => card.title), [
        'Dompet',
        'Kunci motor',
        'Payung lipat',
      ]);
      final first = tester.getRect(cards.at(0));
      final second = tester.getRect(cards.at(1));
      final third = tester.getRect(cards.at(2));
      expect(first.top, second.top);
      expect(first.left, closeTo(tabsRect.left, 0.01));
      expect(second.left, closeTo(first.right + 16, 0.01));
      expect(second.right, closeTo(tabsRect.right, 0.01));
      expect(third.left, first.left);
      expect(third.width, first.width);
      expect(third.top, greaterThan(first.top));
      for (var index = 0; index < allCards.length; index++) {
        expect(allCards.elementAt(index).featured, isFalse);
        final surface = find.descendant(
          of: cards.at(index),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).boxShadow != null,
          ),
        );
        final decoration =
            tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
        expect(
          decoration.color,
          dark ? const Color(0xFF1A1A1E) : AppColors.surface,
        );
      }
      final secondRow = tester.widget<Reveal>(
        find.byKey(const ValueKey('feed-all-1')),
      );
      expect(secondRow.delay, const Duration(milliseconds: 55));
      final oddRow = find.ancestor(of: cards.at(2), matching: find.byType(Row));
      final rightSlot = tester.widget<Row>(oddRow).children.last as Expanded;
      final slot = find.descendant(
        of: oddRow,
        matching: find.byWidget(rightSlot.child),
      );
      expect(tester.getSize(slot), Size(first.width, 0));

      Future<void> select(
        String label,
        String filter,
        List<String> titles,
      ) async {
        final tab = tabFor(label);
        tester.state<ScrollableState>(feed).position.jumpTo(0);
        await tester.pumpAndSettle();
        expectTab(label, selected: false);
        final start = tester.getTopLeft(pill).dx;
        final end = tester.getTopLeft(tab).dx;

        await tester.tap(tab);
        await tester.pump();
        final firstRow = find.byKey(ValueKey('feed-$filter-0'));
        final opacity = find.descendant(
          of: firstRow,
          matching: find.byType(Opacity),
        );
        expect(tester.widget<Opacity>(opacity).opacity, 0);
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          tester.getTopLeft(pill).dx,
          inExclusiveRange(
            start < end ? start : end,
            start < end ? end : start,
          ),
        );
        expect(tester.widget<Opacity>(opacity).opacity, inExclusiveRange(0, 1));
        if (filter == 'all' && size.height == 844) {
          final nextRow = find.byKey(const ValueKey('feed-all-1'));
          final nextOpacity = find.descendant(
            of: nextRow,
            matching: find.byType(Opacity),
          );
          expect(tester.widget<Opacity>(nextOpacity).opacity, 0);
        }
        await tester.pumpAndSettle();
        expectTab(label, selected: true);
        await scrollToCard(titles.last);
        expect(
          tester.widgetList<FeedReportCard>(cards).map((card) => card.title),
          titles,
        );
        expect(tester.takeException(), isNull);
      }

      await select('Hilang', 'lost', ['Dompet', 'Payung lipat']);
      await select('Ditemukan', 'found', ['Kunci motor']);
      await select('Terbaru', 'all', ['Dompet', 'Kunci motor', 'Payung lipat']);

      for (final (title, tag, hasPhoto) in [
        ('Dompet', 'report-photo-lost-3', false),
        ('Kunci motor', 'report-photo-found-3', true),
      ]) {
        tester.state<ScrollableState>(feed).position.jumpTo(0);
        await tester.pumpAndSettle();
        final hero = find.byWidgetPredicate(
          (widget) => widget is Hero && widget.tag == tag,
        );
        expect(find.descendant(of: cards, matching: hero), findsOneWidget);
        await tester.tap(find.text(title));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final galleryHero = find.descendant(
          of: find.byType(ReportDetailView),
          matching: hero,
        );
        // The destination child flies in the Navigator overlay until landing.
        expect(
          find.descendant(of: galleryHero, matching: find.byType(SizedBox)),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        final child = tester.widget<Hero>(galleryHero).child;
        if (hasPhoto) {
          expect((child as Image).image, isA<NetworkImage>());
          expect((child.image as NetworkImage).url, endsWith('/first.jpg'));
          final dots = find.descendant(
            of: find.byType(ReportDetailView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is AnimatedContainer &&
                  widget.constraints?.minHeight == 6,
            ),
          );
          List<double> pillWidths() => List.generate(
            2,
            (index) => tester.getSize(dots.at(index)).width - 6,
          );
          expect(dots, findsNWidgets(2));
          expect(pillWidths(), [18, 6]);
          expect(
            tester.widget<AnimatedContainer>(dots.first).duration,
            const Duration(milliseconds: 200),
          );
          await tester.drag(find.byType(PageView), const Offset(-400, 0));
          await tester.pumpAndSettle();
          expect(pillWidths(), [6, 18]);
          final secondPhoto = find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is NetworkImage &&
                (widget.image as NetworkImage).url.endsWith('/second.jpg'),
          );
          expect(secondPhoto, findsOneWidget);
          expect(
            find.ancestor(of: secondPhoto, matching: find.byType(Hero)),
            findsNothing,
          );
        } else {
          expect(child, isA<ColoredBox>());
        }
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final reducedMotion in [false, true]) {
    testWidgets(
      'Home skeleton while requests are pending (reduced motion $reducedMotion)',
      (tester) async {
        final pending = Completer<void>();
        final api = ApiClient();
        api.dio.interceptors.clear();
        api.dio.httpClientAdapter = FakeHttpClientAdapter((
          request,
          handler,
        ) async {
          await pending.future;
          handler.resolve(
            Response(requestOptions: request, data: {'data': []}),
          );
        });

        await pump(
          tester,
          const HomeScreen(),
          const Size(320, 640),
          scale: 1.6,
          apiClient: api,
          disableAnimations: reducedMotion,
          settle: reducedMotion,
        );
        final skeleton = find.byType(FeedSkeletonGrid);
        final cards = find.descendant(
          of: skeleton,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).color == AppColors.surface,
          ),
        );
        expect(cards, findsNWidgets(4));
        final rects = List.generate(
          4,
          (index) => tester.getRect(cards.at(index)),
        );
        expect(rects.first.left, 24);
        expect(rects[1].right, 320 - 24);
        expect(rects[1].left - rects[0].right, 14);
        expect(rects[2].top - rects[0].bottom, 14);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        final fades = find.descendant(
          of: skeleton,
          matching: find.byType(FadeTransition),
        );
        expect(fades, findsNWidgets(4));
        final opacity = tester.widget<FadeTransition>(fades.first).opacity;
        expect(opacity.value, 1);
        await tester.pump(const Duration(milliseconds: 450));
        expect(opacity.value, reducedMotion ? 1 : inExclusiveRange(0.45, 1));

        if (reducedMotion) {
          final tab = find.widgetWithText(InkWell, 'Ditemukan');
          final align = find.byType(AnimatedAlign);
          final pill = find.descendant(
            of: align,
            matching: find.byType(DecoratedBox),
          );
          expect(tester.widget<AnimatedAlign>(align).duration, Duration.zero);
          await tester.tap(tab);
          await tester.pump();
          expect(
            tester.getTopLeft(pill).dx,
            closeTo(tester.getTopLeft(tab).dx, 0.01),
          );
        }

        pending.complete();
        await tester.pumpAndSettle();
        expect(skeleton, findsNothing);
        expect(find.text('Belum ada laporan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Report card scales on press and resets (reduced motion $reducedMotion)',
      (tester) async {
        var taps = 0;
        await pump(
          tester,
          Scaffold(
            body: FeedReportCard(
              title: 'Dompet',
              isLost: true,
              createdAt: DateTime(2026, 11, 29),
              onTap: () => taps++,
              heroTag: 'report-photo-lost-3',
            ),
          ),
          const Size(390, 844),
          disableAnimations: reducedMotion,
        );
        final card = find.byType(FeedReportCard);
        final scale = find.descendant(
          of: card,
          matching: find.byType(ScaleTransition),
        );
        final scaleConfig = tester.widget<AnimatedScale>(
          find.byType(AnimatedScale),
        );
        expect(
          scaleConfig.duration,
          Duration(milliseconds: reducedMotion ? 0 : 120),
        );
        expect(scaleConfig.curve, Curves.easeOutCubic);
        expect(
          find.byType(Hero),
          reducedMotion ? findsNothing : findsOneWidget,
        );
        double value() => tester.widget<ScaleTransition>(scale).scale.value;
        expect(value(), 1);
        final press = await tester.startGesture(tester.getCenter(card));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 60));
        expect(value(), reducedMotion ? 0.97 : inExclusiveRange(0.97, 1));
        await tester.pump(const Duration(milliseconds: 60));
        expect(value(), 0.97);
        await press.cancel();
        await tester.pumpAndSettle();
        expect(value(), 1);
        expect(taps, 0);

        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(value(), 1);
        expect(taps, 1);
      },
    );
  }

  testWidgets('Detail sections use timed reveals and respect reduced motion', (
    tester,
  ) async {
    final report = LostReport.fromJson({
      'id': '3',
      'title': 'Dompet',
      'description': 'Dompet cokelat',
      'lost_date': '2026-11-29',
    });
    final screen = LostReportDetailScreen(report: report);
    final reveals = [
      for (final delay in [40, 80, 120, 160])
        find.byWidgetPredicate(
          (widget) =>
              widget is Reveal && widget.delay == Duration(milliseconds: delay),
        ),
    ];
    Iterable<double> opacities() => reveals.map((reveal) {
      final fade = find.descendant(of: reveal, matching: find.byType(Opacity));
      return tester.widget<Opacity>(fade).opacity;
    });

    await pump(tester, screen, const Size(390, 844), settle: false);
    expect(opacities(), [0, 0, 0, 0]);
    await tester.pump(const Duration(milliseconds: 100));
    final progress = opacities().toList();
    expect(progress[0], greaterThan(progress[1]));
    expect(progress[1], greaterThan(0));
    expect(progress.skip(2), [0, 0]);
    await tester.pumpAndSettle();
    expect(opacities(), [1, 1, 1, 1]);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(
      tester,
      screen,
      const Size(320, 640),
      scale: 1.6,
      disableAnimations: true,
      settle: false,
    );
    expect(opacities(), [1, 1, 1, 1]);
    expect(find.byType(Hero), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Report card metadata fits Home and Search at 360 dp ($mode)', (
      tester,
    ) async {
      const viewport = Size(360, 800);
      const title = 'Dompet kulit merah';
      const location = 'Laboratorium Telekomunikasi';
      final createdAt = DateTime.now().subtract(
        const Duration(days: 4, hours: 12),
      );
      final api = ApiClient();
      api.dio.interceptors.clear();
      api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
        final reports = switch (request.path) {
          '/lost-reports' => [
            {
              'id': 'dompet',
              'title': title,
              'location_name': location,
              'created_at': createdAt.toUtc().toIso8601String(),
              'status': 'pending',
            },
            {
              'id': 'kunci',
              'title': 'Kunci',
              'created_at': createdAt
                  .subtract(const Duration(days: 1))
                  .toUtc()
                  .toIso8601String(),
              'status': 'pending',
            },
          ],
          '/found-reports' => [],
          _ => throw StateError('Unexpected request: ${request.path}'),
        };
        handler.resolve(
          Response(requestOptions: request, data: {'data': reports}),
        );
      });

      void expectMetadata(Finder card, String time) {
        final locationText = find.descendant(
          of: card,
          matching: find.text(location),
        );
        final timeText = find.descendant(of: card, matching: find.text(time));
        final titleText = find.descendant(of: card, matching: find.text(title));
        expect(locationText, findsOneWidget);
        expect(timeText, findsOneWidget);
        expect(
          find.descendant(of: card, matching: find.textContaining('·')),
          findsNothing,
        );
        final locationRect = tester.getRect(locationText);
        final timeRect = tester.getRect(timeText);
        final titleRect = tester.getRect(titleText);
        final cardRect = tester.getRect(card);
        expect(locationRect.top, greaterThan(titleRect.bottom));
        expect(timeRect.top - locationRect.bottom, closeTo(4, 0.01));
        expect(timeRect.left, locationRect.left);
        final titleStyle = tester.widget<Text>(titleText).style!;
        for (final text in [locationText, timeText]) {
          final widget = tester.widget<Text>(text);
          expect(widget.maxLines, 1);
          expect(widget.overflow, TextOverflow.ellipsis);
          expect(widget.style!.fontSize, lessThan(titleStyle.fontSize!));
          final rect = tester.getRect(text);
          expect(rect.intersect(cardRect), rect);
          final foreground = widget.style!.color!.computeLuminance();
          final backgrounds = mode == ThemeMode.light
              ? [const Color(0xFFFFFFFF)]
              : [const Color(0xFF222226), const Color(0xFF1A1A1E)];
          for (final color in backgrounds) {
            final background = color.computeLuminance();
            final ratio = foreground > background
                ? (foreground + 0.05) / (background + 0.05)
                : (background + 0.05) / (foreground + 0.05);
            expect(ratio, greaterThanOrEqualTo(4.5));
          }
        }
        expect(
          tester.widget<Text>(timeText).style!.fontWeight,
          FontWeight.w600,
        );
        expect(tester.takeException(), isNull);
      }

      await pump(
        tester,
        const HomeScreen(),
        viewport,
        apiClient: api,
        themeMode: mode,
        disableAnimations: true,
      );
      final feedCards = find.byType(FeedReportCard);
      expect(feedCards, findsNWidgets(2));
      final first = tester.getRect(feedCards.first);
      final second = tester.getRect(feedCards.last);
      expect(first.width, 148);
      expect(second.width, first.width);
      expect(first.top, second.top);
      expect(second.left - first.right, 16);
      final titleRect = tester.getRect(find.text(title));
      expect(titleRect.height, closeTo(2 * 16 * 1.28, 2));
      expectMetadata(feedCards.first, '4 hari lalu');

      await pump(
        tester,
        const SearchScreen(),
        viewport,
        apiClient: api,
        themeMode: mode,
        disableAnimations: true,
      );
      final searchCards = find.byType(ReportCard);
      expect(searchCards, findsNWidgets(2));
      expect(tester.getSize(searchCards.first).width, 328);
      expectMetadata(
        searchCards.first,
        DateFormat('dd MMM yyyy', 'id_ID').format(createdAt),
      );
    });
  }

  testWidgets('Report metadata uses no space for missing values', (
    tester,
  ) async {
    const location = 'Laboratorium Telekomunikasi';
    const time = '4 hari lalu';
    for (final (locationInput, timeInput, visible) in [
      (location, null, location),
      (' \t ', time, time),
      (null, '', null),
      ('', ' \n ', null),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: ReportCardMetadata(
                location: locationInput,
                timeLabel: timeInput,
              ),
            ),
          ),
        ),
      );
      final metadata = find.byType(ReportCardMetadata);
      final text = find.descendant(of: metadata, matching: find.byType(Text));
      if (visible == null) {
        expect(text, findsNothing);
        expect(tester.getSize(metadata), Size.zero);
      } else {
        expect(text, findsOneWidget);
        expect(tester.widget<Text>(text).data, visible);
        expect(
          tester.getSize(metadata).height - tester.getSize(text).height,
          4,
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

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
  for (final (isLost, size, scale) in [
    (false, const Size(390, 844), 1.0),
    (false, const Size(390, 844), 1.6),
    (false, const Size(320, 640), 1.6),
    (true, const Size(390, 844), 1.6),
    (true, const Size(320, 640), 1.6),
  ]) {
    final kind = isLost ? 'lost' : 'found';
    testWidgets('Detail cards, map and $kind claim at $size / $scale', (
      tester,
    ) async {
      const title = 'Dompet kulit cokelat';
      final code = isLost ? 'LST-261129-AB12' : 'FND-261129-AB12';
      final description = isLost
          ? 'Dompet terakhir terlihat di gedung kuliah. Di dalam dompet ada '
                'kartu mahasiswa dan kartu perpustakaan.'
          : 'Dompet ditemukan dekat ruang kelas.';
      final location = isLost
          ? 'Gedung Perkuliahan Teknik Informatika, dekat tangga lantai dua'
          : 'Gedung Sekolah A, lantai 2';
      final reporter = isLost
          ? 'Nama pelapor dengan beberapa kata'
          : 'Pelapor Pengujian';
      final json = <String, dynamic>{
        'id': 'fixture',
        'reporter_id': 'reporter',
        'code': code,
        'title': title,
        'description': description,
        'category': isLost ? 'Kategori dengan nama panjang' : 'dompet',
        'lost_date': '2026-11-29T13:45:00',
        'found_date': '2026-11-29T13:45:00',
        'latitude': -7.05,
        'longitude': 110.43,
        'location_name': location,
        'reporter': {'id': 'reporter', 'name': reporter},
      };
      final report = isLost
          ? LostReport.fromJson(json)
          : FoundReport.fromJson(json);
      final screen = switch (report) {
        LostReport() => LostReportDetailScreen(report: report),
        FoundReport() => FoundReportDetailScreen(report: report),
        _ => throw StateError('Unknown report type'),
      };
      await pump(tester, screen, size, scale: scale);

      final titleStyle = tester.widget<Text>(find.text(title)).style!;
      expect(titleStyle.fontSize, inInclusiveRange(26, 28));
      expect(titleStyle.fontWeight, FontWeight.bold);
      expect(titleStyle.height, 1.25);
      expect(titleStyle.color, AppColors.text);
      final metadata = tester.widget<Text>(find.textContaining('$code · '));
      expect(metadata.style?.color, AppColors.textSecondary);

      final dateLabel = isLost ? 'Waktu Kehilangan' : 'Waktu Ditemukan';
      final locationLabel = isLost ? 'Lokasi Kehilangan' : 'Lokasi Penemuan';
      final sectionCards = [
        detailCard(dateLabel),
        detailCard('Deskripsi'),
        detailCard(locationLabel),
        detailCard('Dilaporkan oleh'),
      ];
      final sections = <DecoratedBox>{};
      for (final card in sectionCards) {
        expect(card, findsOneWidget);
        final box = tester.widget<DecoratedBox>(card);
        sections.add(box);
        final decoration = box.decoration as BoxDecoration;
        expect(decoration.color, AppColors.surface);
        expect(decoration.border, Border.all(color: AppColors.border));
      }
      expect(sections, hasLength(4));
      for (var i = 1; i < sectionCards.length; i++) {
        expect(
          tester.getTopLeft(sectionCards[i]).dy -
              tester.getBottomLeft(sectionCards[i - 1]).dy,
          closeTo(14, 0.01),
        );
      }

      final summary = sectionCards[0];
      for (final text in [
        'Kategori',
        isLost ? 'Kategori dengan nama panjang' : 'Dompet',
        isLost ? '29 Nov 2026' : '29 Nov 2026, 13:45',
      ]) {
        expect(
          find.descendant(of: summary, matching: find.text(text)),
          findsOneWidget,
        );
      }
      final divider = find.descendant(
        of: summary,
        matching: find.byType(Divider),
      );
      expect(tester.widget<Divider>(divider).height, 20);
      final descriptionText = tester.widget<Text>(
        find.descendant(of: sectionCards[1], matching: find.text(description)),
      );
      expect(descriptionText.style?.color, AppColors.text);
      expect(descriptionText.style?.height, 1.6);
      expect(find.text('Riwayat Status'), findsNothing);

      final claimAction = find.text(
        isLost ? 'Aku Menemukan Barang Ini' : 'Ajukan Claim',
      );
      expect(claimAction.hitTestable(), findsOneWidget);
      expect(find.byTooltip('Chat').hitTestable(), findsOneWidget);
      final map = find.byType(FlutterMap);
      await tester.scrollUntilVisible(map, 160);
      await tester.pumpAndSettle();
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(find.text(location), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('© OpenStreetMap contributors')).dy,
        greaterThan(tester.getBottomLeft(map).dy),
      );
      await tester.scrollUntilVisible(find.text(reporter), 120);
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(CustomScrollView));
      final reporterRect = tester.getRect(find.text(reporter));
      expect(reporterRect.top, greaterThan(viewport.top + kToolbarHeight));
      expect(reporterRect.bottom, lessThan(viewport.bottom));
      expect(claimAction.hitTestable(), findsOneWidget);
      expect(find.byTooltip('Chat').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(claimAction);
      await tester.pumpAndSettle();
      final claim = tester.widget<ClaimScreen>(find.byType(ClaimScreen));
      expect(isLost ? claim.lostReport : claim.foundReport, same(report));
      expect(tester.takeException(), isNull);
    });
  }
}
