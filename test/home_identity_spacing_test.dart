import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/widgets/app_surface.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:campus_lostfound_mobile/widgets/home_profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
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
  required AuthProvider auth,
  VoidCallback? onOpenProfile,
  Size size = const Size(390, 844),
  TextScaler textScaler = TextScaler.noScaling,
  ThemeMode themeMode = ThemeMode.light,
  double bottomNavigationClearance = 0,
}) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    ChangeNotifierProvider<AuthProvider>.value(value: auth),
    Provider<ChatService>(create: (_) => ChatService(api)),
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
      child: HomeScreen(
        onOpenProfile: onOpenProfile,
        bottomNavigationClearance: bottomNavigationClearance,
      ),
    ),
  ),
);

void main() {
  testWidgets('avatar foto dan fallback inisial tampil tanpa ikon lonceng', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(
          id: 'me',
          name: 'Mahasiswa Polines',
          profileImageUrl: 'https://example.test/avatar.jpg',
        ),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    expect(find.byType(HomeProfileAvatar), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon && widget.icon.toString().contains('notifications'),
      ),
      findsNothing,
    );

    final image = tester.widget<Image>(
      find
          .descendant(
            of: find.byType(HomeProfileAvatar),
            matching: find.byType(Image),
          )
          .first,
    );
    expect(image.image, isA<NetworkImage>());

    auth.updateUser(User(id: 'me', name: 'Mahasiswa Polines'));
    await tester.pump();

    expect(find.text('MP'), findsOneWidget);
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

  testWidgets('nama kosong tidak menampilkan sapaan atau crash', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)..updateUser(User(id: 'me', name: '  '));

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    expect(find.textContaining('Halo,'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sapaan tetap aman dengan textScaler 2.0', (tester) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(User(id: 'me', name: 'Anindya Putri Maharani'));

    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(
      _app(
        api: api,
        auth: auth,
        size: const Size(320, 640),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pump();

    final greeting = find.text('Halo, Anindya');
    expect(greeting, findsOneWidget);

    final text = tester.widget<Text>(greeting);
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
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

      final cards = find.byType(FeedReportCard);
      expect(cards, findsWidgets);
      final firstCard = tester.getRect(cards.first);
      expect(firstCard.top - capsule.bottom, greaterThanOrEqualTo(16));
      expect(
        (firstCard.top - capsule.bottom).remainder(4).abs(),
        lessThan(0.01),
      );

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
