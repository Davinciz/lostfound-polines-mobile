import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';
import 'package:campus_lostfound_mobile/widgets/app_surface.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:campus_lostfound_mobile/widgets/home_profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async =>
      [];

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async => PaginatedResponse(
    data: [
      LostReport.fromJson({
        'id': 'lost-1',
        'reporter_id': 'me',
        'title': 'Dompet hitam',
        'description': 'Hilang di kampus',
        'category': 'dompet',
        'lost_date': '2026-12-01T00:00:00Z',
        'photo_urls': <String>[],
        'status': 'pending',
        'created_at': '2026-12-01T00:00:00Z',
        'updated_at': '2026-12-01T00:00:00Z',
      }),
    ],
    currentPage: 1,
    lastPage: 1,
    total: 1,
  );

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async => PaginatedResponse(
    data: [
      FoundReport.fromJson({
        'id': 'found-1',
        'reporter_id': 'me',
        'title': 'Kunci motor',
        'description': 'Ditemukan di parkiran',
        'category': 'lainnya',
        'found_date': '2026-12-02T00:00:00Z',
        'photo_urls': <String>[],
        'status': 'pending',
        'created_at': '2026-12-02T00:00:00Z',
        'updated_at': '2026-12-02T00:00:00Z',
      }),
    ],
    currentPage: 1,
    lastPage: 1,
    total: 1,
  );
}

Widget _app({
  required ApiClient api,
  AuthProvider? auth,
  Widget? home,
  VoidCallback? onOpenProfile,
  Size size = const Size(390, 844),
  TextScaler textScaler = TextScaler.noScaling,
  ThemeMode themeMode = ThemeMode.light,
  double bottomNavigationClearance = 0,
}) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
    Provider<ChatService>(
      create: (_) => ChatService(api),
      dispose: (_, chat) => chat.dispose(),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: themeMode,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child!,
    ),
    home: SizedBox.fromSize(
      size: size,
      child:
          home ??
          HomeScreen(
            onOpenProfile: onOpenProfile,
            bottomNavigationClearance: bottomNavigationClearance,
          ),
    ),
  ),
);

void main() {
  testWidgets('beranda dan avatar tetap tampil tanpa AuthProvider', (
    tester,
  ) async {
    await tester.pumpWidget(_app(api: _Api()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Kehilangan sesuatu\nhari ini?'), findsOneWidget);
    expect(find.textContaining('Halo,'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(HomeProfileAvatar),
        matching: find.text('?'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('avatar memakai inisial saat foto jaringan gagal dimuat', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(
          id: 'me',
          name: 'Dorama [IK-2B] Aster',
          profileImageUrl: 'https://example.test/avatar.jpg',
        ),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    // HTTP bawaan widget test selalu mengembalikan 400 tanpa akses jaringan.
    await tester.pumpAndSettle();

    expect(find.byType(HomeProfileAvatar), findsOneWidget);
    expect(find.byType(AppLogo), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon && widget.icon.toString().contains('notifications'),
      ),
      findsNothing,
    );

    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(HomeProfileAvatar),
        matching: find.byType(Image),
      ),
    );
    expect(image.image, isA<NetworkImage>());
    expect(find.text('DA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('avatar menampilkan inisial untuk URL foto kosong', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(id: 'me', name: 'Dorama [0.00.00.0.00]', profileImageUrl: '  '),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    expect(find.text('D'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomeProfileAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
  });

  testWidgets('tap avatar memanggil onOpenProfile ketika diberikan', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(User(id: 'me', name: 'Mahasiswa Polines'));
    var opened = 0;

    await tester.pumpWidget(
      _app(api: api, auth: auth, onOpenProfile: () => opened++),
    );
    await tester.pump();

    await tester.tap(find.byType(HomeProfileAvatar));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('tap avatar mendorong route ProfilScreen sebagai fallback', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(id: 'me', name: 'Mahasiswa Polines', email: 'test@example.test'),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    await tester.tap(find.byType(HomeProfileAvatar));
    await tester.pumpAndSettle();

    expect(find.byType(ProfilScreen), findsOneWidget);
  });

  testWidgets('tap avatar memilih tab Profil dan mempertahankan bottom nav', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(User(id: 'me', name: 'Dorama Aster Galaksi'));
    final badge = UnreadBadgeNotifier(
      loadConversations: api.getConversations,
      isSessionActive: () => true,
    );
    final fcm = FcmService(
      apiClient: api,
      auth: auth,
      router: NotificationRouter(
        navigatorKey: GlobalKey<NavigatorState>(),
        apiClient: api,
        auth: auth,
      ),
      unreadBadgeNotifier: badge,
      enabled: false,
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      fcm.dispose();
      badge.dispose();
      auth.dispose();
      api.dio.close();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: badge),
          Provider<FcmService>.value(value: fcm),
        ],
        child: _app(api: api, auth: auth, home: const MainTabScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final nav = find.byType(AppBottomNav).hitTestable();
    expect(tester.widget<AppBottomNav>(nav).selectedIndex, 0);

    await tester.tap(find.byType(HomeProfileAvatar));
    await tester.pumpAndSettle();

    expect(tester.widget<AppBottomNav>(nav).selectedIndex, 3);
    final profile = find.byType(ProfilScreen).hitTestable();
    expect(profile, findsOneWidget);
    expect(tester.widget<ProfilScreen>(profile).isActive, isTrue);
    expect(Navigator.of(tester.element(profile)).canPop(), isFalse);
  });

  testWidgets('sapaan memakai nama depan untuk nama biasa dan satu kata', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(User(id: 'me', name: 'Ruji Dix Lontohu'));

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    expect(find.text('Halo, Ruji'), findsOneWidget);

    auth.updateUser(User(id: 'me', name: 'Steven'));
    await tester.pump();

    expect(find.text('Halo, Steven'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('nama panjang dipotong satu baris dengan ellipsis', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(
          id: 'me',
          name: 'MahasiswaDenganNamaSangatPanjangSekali Polines Jawa Tengah',
        ),
      );

    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(api: api, auth: auth, size: const Size(320, 640)),
    );
    await tester.pump();

    final greeting = find.text('Halo, MahasiswaDenganNamaSangatPanjangSekali');
    expect(greeting, findsOneWidget);

    final text = tester.widget<Text>(greeting);
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.getRect(greeting).width, lessThanOrEqualTo(272));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sapaan dan kedua avatar menyaring nama dengan aturan yang sama',
    (tester) async {
      final api = _Api();
      final auth = AuthProvider(api)
        ..updateUser(User(id: 'me', name: '[IK-2B] Dorama Aster'));

      await tester.pumpWidget(_app(api: api, auth: auth));
      await tester.pump();

      final homeAvatar = find.byType(HomeProfileAvatar);
      expect(find.text('Halo, Dorama'), findsOneWidget);
      expect(
        find.descendant(of: homeAvatar, matching: find.text('DA')),
        findsOneWidget,
      );

      auth.updateUser(User(id: 'me', name: 'Dorama [3.34.24]'));
      await tester.pump();
      expect(find.text('Halo, Dorama'), findsOneWidget);
      expect(
        find.descendant(of: homeAvatar, matching: find.text('D')),
        findsOneWidget,
      );

      auth.updateUser(User(id: 'me', name: '[0.00.00.0.00]'));
      await tester.pump();
      expect(find.textContaining('Halo,'), findsNothing);
      expect(
        find.descendant(of: homeAvatar, matching: find.text('?')),
        findsOneWidget,
      );

      await tester.tap(homeAvatar);
      await tester.pumpAndSettle();
      final profileAvatar = find.byType(CircleAvatar);
      expect(
        find.descendant(of: profileAvatar, matching: find.text('?')),
        findsOneWidget,
      );

      auth.updateUser(User(id: 'me', name: '123 Dorama (Mahasiswa) # Galaksi'));
      await tester.pump();
      expect(
        find.descendant(of: profileAvatar, matching: find.text('DG')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'sapaan setara headline pada 360 dp dengan textScaler 2.0 ($themeMode)',
      (tester) async {
        const size = Size(360, 800);
        const firstName = 'MahasiswaDenganNamaSangatPanjangSekali';
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final api = _Api();
        final auth = AuthProvider(api)
          ..updateUser(User(id: 'me', name: '[IK-2B] $firstName Polines'));
        await tester.pumpWidget(
          _app(
            api: api,
            auth: auth,
            size: size,
            themeMode: themeMode,
            textScaler: const TextScaler.linear(2),
          ),
        );
        await tester.pumpAndSettle();

        final greeting = find.text('Halo, $firstName');
        final headline = find.text('Kehilangan sesuatu\nhari ini?');
        final greetingText = tester.widget<Text>(greeting);
        final headlineText = tester.widget<Text>(headline);
        final greetingContext = tester.element(greeting);
        expect(greetingText.style, headlineText.style);
        expect(greetingText.style?.color, AppColors.of(greetingContext).text);
        expect(MediaQuery.textScalerOf(greetingContext).scale(32), 64);
        expect(greetingText.maxLines, 1);
        expect(greetingText.overflow, TextOverflow.ellipsis);
        expect(tester.getRect(greeting).right, lessThanOrEqualTo(336));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('spacing vertikal kelipatan 4 tanpa overflow dan clearance', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final api = _Api();
      final auth = AuthProvider(api)
        ..updateUser(User(id: 'me', name: 'Mahasiswa Polines'));

      await tester.pumpWidget(
        _app(
          api: api,
          auth: auth,
          themeMode: themeMode,
          bottomNavigationClearance: 96,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();

      final header = tester.getRect(find.byType(HomeProfileAvatar));
      final greeting = tester.getRect(find.text('Halo, Mahasiswa'));
      final headline = tester.getRect(
        find.text('Kehilangan sesuatu\nhari ini?'),
      );
      final search = tester.getRect(
        find.ancestor(
          of: find.text('Cari barang...'),
          matching: find.byType(AppSurface),
        ),
      );
      final capsule = tester.getRect(
        find.ancestor(
          of: find.text('Terbaru'),
          matching: find.byType(AppSurface),
        ),
      );

      void expectMultiple4(double value) {
        expect(value.remainder(4).abs(), lessThan(0.01));
      }

      expect(header.top.remainder(4).abs(), lessThan(0.01));
      expect((greeting.top - header.bottom).remainder(4).abs(), lessThan(0.01));
      expect(
        (headline.top - greeting.bottom).remainder(4).abs(),
        lessThan(0.01),
      );
      expect(search.top - headline.bottom, 16);
      expect(capsule.top - search.bottom, 16);

      expectMultiple4(greeting.top - header.bottom);
      expectMultiple4(headline.top - greeting.bottom);
      expectMultiple4(search.top - headline.bottom);
      expectMultiple4(capsule.top - search.bottom);

      final firstCard = find.byKey(const ValueKey((false, 'found-1')));
      final scrollable = find.byType(Scrollable);
      await tester.scrollUntilVisible(firstCard, 96, scrollable: scrollable);
      await tester.pumpAndSettle();
      final offset = tester.state<ScrollableState>(scrollable).position.pixels;
      final gapBeforeCards =
          tester.getTopLeft(firstCard).dy + offset - capsule.bottom;
      expect(gapBeforeCards, greaterThanOrEqualTo(16));
      expectMultiple4(gapBeforeCards);

      final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
      expect(home.bottomNavigationClearance, 96);
      final bottomPadding = tester
          .widgetList<SliverPadding>(find.byType(SliverPadding))
          .map((padding) => padding.padding.resolve(TextDirection.ltr).bottom)
          .where((padding) => padding >= 96)
          .isNotEmpty;
      expect(bottomPadding, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
