import 'dart:math' as math;

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/my_claims_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/edit_profile_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/my_reports_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

/// Viewport kecil (Design.md): semua layar harus rapi di 360x800.
const _size = Size(360, 800);
const _safeBottom = 24.0;

/// Sama dengan formula MainTabScreen untuk Floating Bottom Nav Bar.
const _clearance =
    _safeBottom + AppBottomNav.height + AppBottomNav.bottomGap + 12;

/// Token kontras yang diminta: kuning primary Gelap + teks hitam.
const _darkPrimary = Color(0xFFF5C400);
const _darkOnPrimary = Color(0xFF111111);

const _storageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

final _user = User(
  id: 'me',
  name: 'Mahasiswa Polines',
  nim: '0000000000',
  email: 'demo7@example.test',
  whatsapp: '081000000001',
  waVisible: true,
);

// ---------------------------------------------------------------------------
// Fake API: tidak menyentuh jaringan, termasuk master data gedung.
// ---------------------------------------------------------------------------

class _FakeApi extends ApiClient {
  _FakeApi({
    this.serverError = false,
    this.lostCount = 6,
    this.foundCount = 4,
  }) {
    dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) async {
      // /buildings dipakai bottom sheet filter; balas list kosong.
      handler.resolve(
        Response<dynamic>(
          requestOptions: request,
          statusCode: 200,
          data: <dynamic>[],
        ),
      );
    });
  }

  final bool serverError;
  final int lostCount;
  final int foundCount;

  static const _claimCount = 5;

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    if (serverError) throw _serverError('/lost-reports');
    return PaginatedResponse(
      data: [for (var index = 1; index <= lostCount; index++) _lost(index)],
      currentPage: 1,
      lastPage: 1,
      total: lostCount,
    );
  }

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    if (serverError) throw _serverError('/found-reports');
    return PaginatedResponse(
      data: [for (var index = 1; index <= foundCount; index++) _found(index)],
      currentPage: 1,
      lastPage: 1,
      total: foundCount,
    );
  }

  @override
  Future<PaginatedResponse<Claim>> getClaims({
    String? status,
    int page = 1,
    int perPage = 20,
  }) async {
    if (serverError) throw _serverError('/claims');
    return PaginatedResponse(
      data: [for (var index = 1; index <= _claimCount; index++) _claim(index)],
      currentPage: 1,
      lastPage: 1,
      total: _claimCount,
    );
  }
}

DioException _serverError(String path) => DioException(
  requestOptions: RequestOptions(path: path),
  response: Response(
    requestOptions: RequestOptions(path: path),
    statusCode: 500,
    data: {'message': 'Internal Server Error'},
  ),
  type: DioExceptionType.badResponse,
);

DateTime _createdAt(int index) =>
    DateTime.utc(2026, 1, 1).subtract(Duration(minutes: index));

LostReport _lost(int index) => LostReport.fromJson({
  'id': 'lost-$index',
  'code': 'LST-260101-000$index',
  'reporter_id': 'me',
  'title': 'Dompet $index',
  'description': 'Deskripsi barang hilang $index',
  'category': 'dompet',
  'lost_date': _createdAt(index).toIso8601String(),
  'location_name': 'Kantin Polines',
  'building_id': null,
  'photo_urls': <String>[],
  'status': 'pending',
  'created_at': _createdAt(index).toIso8601String(),
  'updated_at': _createdAt(index).toIso8601String(),
});

FoundReport _found(int index) => FoundReport.fromJson({
  'id': 'found-$index',
  'code': 'FND-260101-000$index',
  'reporter_id': 'reporter-$index',
  'title': 'Temuan $index',
  'description': 'Deskripsi barang temuan $index',
  'category': 'dompet',
  'found_date': _createdAt(index).toIso8601String(),
  'location_name': 'Perpustakaan Polines',
  'photo_urls': <String>[],
  'status': 'pending',
  'created_at': _createdAt(index).toIso8601String(),
  'updated_at': _createdAt(index).toIso8601String(),
});

Claim _claim(int index) => Claim(
  id: 'claim-$index',
  claimantId: 'me',
  status: ClaimStatus.pending,
  reason: 'Bukti kepemilikan $index',
  foundReport: _found(index),
  createdAt: _createdAt(index),
);

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

Widget _app({
  required Widget home,
  required _FakeApi api,
  required bool dark,
  bool disableAnimations = false,
  User? user,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiClient>.value(value: api),
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(api)..updateUser(user ?? _user),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: home,
    ),
  );
}

Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _size;
  tester.view.padding = const FakeViewPadding(top: 20, bottom: _safeBottom);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
}

/// Shell minimal: layar tab + Floating Bottom Nav Bar seperti MainTabScreen.
Widget _navShell(Widget screen) => Scaffold(
  body: Stack(
    fit: StackFit.expand,
    children: [
      screen,
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: AppBottomNav(
          selectedIndex: 3,
          unreadCount: 0,
          onSelect: (_) {},
          onReport: () {},
        ),
      ),
    ],
  ),
);

final _navStadium = find.descendant(
  of: find.byType(AppBottomNav),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is ShapeDecoration &&
        (widget.decoration as ShapeDecoration).shadows?.isNotEmpty == true,
  ),
);

Finder _verticalScrollWithin(Finder tab) => find
    .descendant(
      of: tab,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    )
    .hitTestable();

Future<void> _scrollToEnd(WidgetTester tester, Finder scrollable) async {
  final position = tester.state<ScrollableState>(scrollable).position;
  expect(position.maxScrollExtent, greaterThan(0));
  for (var drag = 0; drag < 16 && position.extentAfter > 0.1; drag++) {
    final bounds = tester.getRect(scrollable);
    await tester.dragFrom(
      Offset(bounds.center.dx, bounds.top + bounds.height * 0.65),
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
  }
  expect(position.extentAfter, closeTo(0, 0.1));
  expect(tester.getRect(scrollable).bottom, _size.height);
}

void _expectAboveNav(WidgetTester tester, Finder lastItem) {
  expect(lastItem.hitTestable(), findsOneWidget);
  expect(
    tester.getRect(lastItem).bottom,
    lessThanOrEqualTo(tester.getRect(_navStadium).top - 10),
  );
}

double _opacityOf(WidgetTester tester, Finder child) => tester
    .widget<Opacity>(
      find.ancestor(of: child, matching: find.byType(Opacity)).first,
    )
    .opacity;

// ---------------------------------------------------------------------------
// Kontrak tombol aksi: rounded 12 dp + kontras teks.
// ---------------------------------------------------------------------------

/// Hanya tombol aksi teks (bukan IconButton, yang di M3 juga turunan
/// [ButtonStyleButton] tetapi tidak memakai kontrak radius 12 dp).
Finder get _actionButtons => find.byWidgetPredicate(
  (widget) =>
      widget is FilledButton ||
      widget is ElevatedButton ||
      widget is OutlinedButton ||
      widget is TextButton,
);

ButtonStyle? _themeButtonStyle(Widget button, ThemeData theme) {
  if (button is FilledButton) return theme.filledButtonTheme.style;
  if (button is ElevatedButton) return theme.elevatedButtonTheme.style;
  if (button is OutlinedButton) return theme.outlinedButtonTheme.style;
  if (button is TextButton) return theme.textButtonTheme.style;
  return null;
}

Color? _buttonBackground(ButtonStyleButton button, ThemeData theme) {
  final themeStyle = _themeButtonStyle(button, theme);
  return (button.style?.backgroundColor ?? themeStyle?.backgroundColor)
      ?.resolve(<WidgetState>{});
}

Color? _labelColor(WidgetTester tester, ButtonStyleButton button) {
  final richTexts = find.descendant(
    of: find.byWidget(button),
    matching: find.byType(RichText),
  );
  for (final element in richTexts.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final style = paragraph.text.style;
    // Lewati glyph ikon (MaterialIcons); yang dinilai adalah warna label.
    if (style?.fontFamily == 'MaterialIcons') continue;
    return style?.color;
  }
  return null;
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Semua tombol aksi wajib radius 12 dp dan teksnya kontras di kedua tema.
void _expectActionButtons(WidgetTester tester) {
  expect(_actionButtons, findsWidgets, reason: 'layar harus punya tombol aksi');
  final theme = Theme.of(tester.element(_actionButtons.first));
  final surface = AppColors.of(tester.element(_actionButtons.first)).surface;

  for (final button in tester.widgetList<ButtonStyleButton>(_actionButtons)) {
    final themeStyle = _themeButtonStyle(button, theme);
    final shape = (button.style?.shape ?? themeStyle?.shape)?.resolve(
      <WidgetState>{},
    );
    expect(
      shape,
      isA<RoundedRectangleBorder>(),
      reason: '${button.runtimeType} wajib memakai RoundedRectangleBorder',
    );
    final radius = (shape! as RoundedRectangleBorder).borderRadius.resolve(
      TextDirection.ltr,
    );
    expect(
      radius,
      BorderRadius.circular(12),
      reason: '${button.runtimeType} wajib Rounded 12 dp',
    );

    final background = _buttonBackground(button, theme);
    final behind = background == null || background == Colors.transparent
        ? surface
        : background;
    final label = _labelColor(tester, button);
    expect(label, isNotNull, reason: '${button.runtimeType} tanpa warna teks');
    expect(
      _contrastRatio(label!, behind),
      greaterThanOrEqualTo(4.5),
      reason:
          'kontras teks ${button.runtimeType} ($label di atas $behind) '
          'kurang dari 4.5:1',
    );
  }
}

/// Tombol primary kuning di Mode Gelap wajib berteks hitam (#111111).
void _expectDarkPrimaryButton(WidgetTester tester) {
  var checked = 0;
  for (final button in tester.widgetList<ButtonStyleButton>(_actionButtons)) {
    if (_buttonBackground(
          button,
          Theme.of(tester.element(_actionButtons.first)),
        ) !=
        _darkPrimary) {
      continue;
    }
    checked++;
    expect(
      _labelColor(tester, button),
      _darkOnPrimary,
      reason: 'tombol primary kuning Gelap wajib teks #111111',
    );
  }
  expect(
    checked,
    greaterThan(0),
    reason: 'harus ada tombol primary kuning di Mode Gelap',
  );
}

/// Tombol primary Terang (hitam) wajib berteks putih.
void _expectLightPrimaryButton(WidgetTester tester) {
  final theme = Theme.of(tester.element(_actionButtons.first));
  var checked = 0;
  for (final button in tester.widgetList<ButtonStyleButton>(_actionButtons)) {
    if (_buttonBackground(button, theme) != AppPalette.light.primary) continue;
    checked++;
    expect(_labelColor(tester, button), AppPalette.light.onPrimary);
  }
  expect(checked, greaterThan(0));
}

// ---------------------------------------------------------------------------

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (name, initials) in const [
    ('Dorama [0.00.00.0.00]', 'D'),
    ('Dorama (IK-2B) Aster', 'DA'),
    ('[0.00.00.0.00]', '?'),
    ('', '?'),
  ]) {
    testWidgets('edit profile avatar renders $initials for "$name"', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: const EditProfileScreen(),
          api: _FakeApi(),
          dark: true,
          disableAnimations: true,
          user: User(id: 'me', name: name),
        ),
      );
      await tester.pumpAndSettle();

      final avatar = find.byType(InitialsAvatar);
      expect(
        find.descendant(of: avatar, matching: find.text(initials)),
        findsOneWidget,
      );
    });
  }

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

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_storageChannel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_storageChannel, null);
  });

  // 1. Render bersih di kedua tema pada viewport 360x800.
  const screens = <(String, Widget, String)>[
    ('SearchScreen', SearchScreen(), 'Cari barang hilang atau ditemukan'),
    ('MyReportsScreen', MyReportsScreen(), 'Dompet 1'),
    ('MyClaimsScreen', MyClaimsScreen(), 'Temuan 1'),
    ('ProfilScreen', ProfilScreen(), 'Edit Profil'),
    ('EditProfileScreen', EditProfileScreen(), 'Simpan nomor WhatsApp'),
  ];

  for (final dark in [false, true]) {
    final theme = dark ? 'Gelap' : 'Terang';
    for (final (name, screen, expectedText) in screens) {
      testWidgets('$name render bersih 360x800 mode $theme', (tester) async {
        await _pump(tester, _app(home: screen, api: _FakeApi(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text(expectedText), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('SearchScreen bottom sheet Filter render bersih mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(home: const SearchScreen(), api: _FakeApi(), dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();

      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Terapkan Filter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // 2. Tombol aksi rounded 12 dp + kontras teks.
  for (final dark in [false, true]) {
    final theme = dark ? 'Gelap' : 'Terang';

    testWidgets('SearchScreen CTA error rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: const SearchScreen(),
          api: _FakeApi(serverError: true),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Dompet');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Server bermasalah'), findsOneWidget);
      _expectActionButtons(tester);
      dark
          ? _expectDarkPrimaryButton(tester)
          : _expectLightPrimaryButton(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Bottom sheet filter tombol rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(home: const SearchScreen(), api: _FakeApi(), dark: dark),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();

      _expectActionButtons(tester);
      dark
          ? _expectDarkPrimaryButton(tester)
          : _expectLightPrimaryButton(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MyReportsScreen CTA error rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: const MyReportsScreen(),
          api: _FakeApi(serverError: true),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Server bermasalah'), findsOneWidget);
      _expectActionButtons(tester);
      dark
          ? _expectDarkPrimaryButton(tester)
          : _expectLightPrimaryButton(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MyClaimsScreen CTA error rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: const MyClaimsScreen(),
          api: _FakeApi(serverError: true),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Server bermasalah'), findsOneWidget);
      _expectActionButtons(tester);
      dark
          ? _expectDarkPrimaryButton(tester)
          : _expectLightPrimaryButton(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfilScreen tombol aksi rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(home: const ProfilScreen(), api: _FakeApi(), dark: dark),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Profil'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
      _expectActionButtons(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('EditProfileScreen Simpan rounded 12 & kontras mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(home: const EditProfileScreen(), api: _FakeApi(), dark: dark),
      );
      await tester.pumpAndSettle();

      final save = find.widgetWithText(FilledButton, 'Simpan nomor WhatsApp');
      expect(save, findsOneWidget);
      _expectActionButtons(tester);
      dark
          ? _expectDarkPrimaryButton(tester)
          : _expectLightPrimaryButton(tester);
      expect(tester.takeException(), isNull);
    });
  }

  // 3. Bottom scroll clearance di atas Floating Bottom Nav Bar.
  for (final dark in [false, true]) {
    final theme = dark ? 'Gelap' : 'Terang';

    testWidgets('SearchScreen clearance aman di atas nav mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: _navShell(
            const SearchScreen(bottomNavigationClearance: _clearance),
          ),
          api: _FakeApi(lostCount: 8, foundCount: 6),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Dompet');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      final scrollable = _verticalScrollWithin(find.byType(SearchScreen));
      await _scrollToEnd(tester, scrollable);
      _expectAboveNav(tester, find.byType(ReportCard).last);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfilScreen clearance aman di atas nav mode $theme', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          home: _navShell(
            const ProfilScreen(bottomNavigationClearance: _clearance),
          ),
          api: _FakeApi(),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = _verticalScrollWithin(find.byType(ProfilScreen));
      await _scrollToEnd(tester, scrollable);
      _expectAboveNav(tester, find.text('Keluar'));
      _expectAboveNav(
        tester,
        find.textContaining('UPT Komputer & Kemahasiswaan'),
      );
      expect(tester.takeException(), isNull);
    });
  }

  // 4. Menghormati MediaQuery.disableAnimationsOf(context).
  testWidgets('ProfilScreen reduced motion langsung tampil penuh', (
    tester,
  ) async {
    await _pump(
      tester,
      _app(
        home: const ProfilScreen(),
        api: _FakeApi(),
        dark: false,
        disableAnimations: true,
      ),
    );

    expect(_opacityOf(tester, find.text('Mahasiswa Polines')), 1);
    expect(_opacityOf(tester, find.text('Laporan Saya')), 1);
    expect(_opacityOf(tester, find.text('Keluar')), 1);
    final scales = tester.widgetList<AnimatedScale>(find.byType(AnimatedScale));
    expect(scales, isNotEmpty);
    for (final scale in scales) {
      expect(scale.duration, Duration.zero);
    }
  });

  testWidgets('ProfilScreen tanpa reduced motion tetap beranimasi', (
    tester,
  ) async {
    await _pump(
      tester,
      _app(home: const ProfilScreen(), api: _FakeApi(), dark: false),
    );

    expect(_opacityOf(tester, find.text('Laporan Saya')), lessThan(1));
    final scales = tester.widgetList<AnimatedScale>(find.byType(AnimatedScale));
    expect(scales, isNotEmpty);
    for (final scale in scales) {
      expect(scale.duration, const Duration(milliseconds: 120));
    }
  });

  testWidgets('Bottom sheet filter reduced motion mematikan animasi chip', (
    tester,
  ) async {
    await _pump(
      tester,
      _app(
        home: const SearchScreen(),
        api: _FakeApi(),
        dark: false,
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();

    final chips = tester.widgetList<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect(chips, isNotEmpty);
    for (final chip in chips) {
      expect(chip.duration, Duration.zero);
    }
  });
}
