import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

Map<String, dynamic> _report(
  String type,
  int rank, {
  String status = 'pending',
}) {
  final created = DateTime.utc(
    2026,
    12,
    9,
    12,
  ).subtract(Duration(minutes: rank)).toIso8601String();
  return {
    'id': 'item-$rank',
    'reporter_id': 'reporter',
    'title': '$type $rank',
    'description': rank <= 3 ? 'Kata kunci khusus' : 'Di kampus',
    'category': 'dompet',
    'building_id': rank.isEven ? 'lab' : null,
    '${type == 'Hilang' ? 'lost' : 'found'}_date': created,
    'created_at': created,
    'updated_at': created,
    'photo_urls': <String>[],
    'status': status,
  };
}

class _ReportApi extends ApiClient {
  final requests = <RequestOptions>[];
  final Completer<void>? pauseInitialSearch;

  _ReportApi({this.pauseInitialSearch}) {
    dio.interceptors.clear();
    dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) async {
      final path = request.path;
      final Object data;
      if (path == '/conversations') {
        data = [];
      } else if (path == '/buildings') {
        data = [
          {'id': 'lab', 'name': 'Laboratorium'},
        ];
      } else {
        requests.add(request);
        final params = request.queryParameters;
        final lost = path == '/lost-reports';
        final type = lost ? 'Hilang' : 'Temuan';
        final query = params['search'] as String?;
        final page = params['page'] as int;
        final perPage = params['per_page'] as int;
        if (query == null) await pauseInitialSearch?.future;

        final reports =
            [
              if (perPage == 50)
                _report(type, 0, status: lost ? 'claimed' : 'returned'),
              for (var rank = 1; rank <= (lost ? 51 : 20); rank++)
                _report(type, rank),
              if (lost && perPage == 50) _report(type, 51),
            ].where((report) {
              final category = params['category'];
              if (category != null && report['category'] != category) {
                return false;
              }
              return query == null ||
                  (report['description'] as String).contains(query);
            }).toList();
        data = {
          'data': reports.skip((page - 1) * perPage).take(perPage).toList(),
          'current_page': page,
          'last_page': (reports.length / perPage).ceil(),
          'total': reports.length,
        };
      }
      handler.resolve(
        Response(requestOptions: request, statusCode: 200, data: data),
      );
    });
  }
}

Widget _app(
  _ReportApi api, {
  Widget home = const SearchScreen(),
  ThemeMode mode = ThemeMode.light,
}) => Provider<ApiClient>.value(
  value: api,
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: mode,
    home: home,
  ),
);

List<String> _searchTitles(WidgetTester tester) => tester
    .widgetList<ReportCard>(find.byType(ReportCard))
    .map((card) => card.title)
    .toList();

Future<void> _goToPage(WidgetTester tester, int page) async {
  final number = find.widgetWithText(TextButton, '$page');
  await tester.ensureVisible(number);
  await tester.tap(number);
  await tester.pumpAndSettle();
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _openFilter(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Filter'));
  await tester.pumpAndSettle();
}

Future<void> _applyFilter(WidgetTester tester) async {
  final apply = find.text('Terapkan Filter');
  await tester.ensureVisible(apply);
  await tester.tap(apply);
  await tester.pumpAndSettle();
}

void main() {
  for (final useCta in [true, false]) {
    testWidgets('Cari terbuka tanpa keyboard lewat ${useCta ? 'CTA' : 'nav'}', (
      tester,
    ) async {
      await _setViewport(tester, const Size(390, 844));
      final api = _ReportApi();
      final auth = AuthProvider(api);
      final chat = ChatService(api);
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
        chat.dispose();
        api.dio.close();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            Provider<ChatService>.value(value: chat),
            ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: badge),
            Provider<FcmService>.value(value: fcm),
          ],
          child: _app(api, home: const MainTabScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.requests, hasLength(2));

      final nav = find.byType(AppBottomNav);
      if (useCta) {
        final button = find.text('Lihat semua');
        final scroll = find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(button, 400, scrollable: scroll);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(button).bottom,
          lessThan(tester.getTopLeft(nav).dy),
        );
        await tester.tap(button);
      } else {
        await tester.tap(find.byTooltip('Cari'));
      }
      await tester.pumpAndSettle();

      expect(tester.widget<AppBottomNav>(nav).selectedIndex, 1);
      expect(
        Navigator.of(tester.element(find.byType(SearchScreen))).canPop(),
        false,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        false,
      );
      expect(tester.testTextInput.isVisible, false);
      expect(find.text('Temuan 1'), findsOneWidget);
      expect(find.text('Hilang 1'), findsOneWidget);
      expect(find.text('Temuan 0'), findsNothing);
      expect(find.text('Hilang 0'), findsNothing);
    });
  }

  testWidgets('Beranda membatasi grid terbaru dan setiap filter ke 10 kartu', (
    tester,
  ) async {
    await _setViewport(tester, const Size(390, 1800));
    final api = _ReportApi();
    addTearDown(api.dio.close);
    await tester.pumpWidget(_app(api, home: const HomeScreen()));
    await tester.pumpAndSettle();

    List<String> titles() => tester
        .widgetList<FeedReportCard>(find.byType(FeedReportCard))
        .map((card) => card.title)
        .toList();
    expect(titles(), [
      for (var rank = 1; rank <= 5; rank++) ...['Temuan $rank', 'Hilang $rank'],
    ]);
    await tester.tap(find.text('Hilang').first);
    await tester.pumpAndSettle();
    expect(titles(), [for (var rank = 1; rank <= 10; rank++) 'Hilang $rank']);
    await tester.tap(find.text('Ditemukan').first);
    await tester.pumpAndSettle();
    expect(titles(), [for (var rank = 1; rank <= 10; rank++) 'Temuan $rank']);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Semua stabil, bebas duplikat, dan kontras AA ($mode)', (
      tester,
    ) async {
      await _setViewport(tester, const Size(360, 2000));
      final api = _ReportApi();
      addTearDown(api.dio.close);
      await tester.pumpWidget(_app(api, mode: mode));
      await tester.pumpAndSettle();

      List<String> titlesFor(int page) => [
        for (var i = (page - 1) * 5 + 1; i <= page * 5; i++) ...[
          'Temuan $i',
          'Hilang $i',
        ],
      ];
      expect(_searchTitles(tester), titlesFor(1));
      expect(api.requests, hasLength(3));
      expect(
        api.requests.every((r) => r.queryParameters['status'] == 'pending'),
        true,
      );

      for (final page in [1, 2]) {
        final finder = find.widgetWithText(TextButton, '$page');
        final style = tester.widget<TextButton>(finder).style!;
        final colors = AppColors.of(tester.element(finder));
        final text = style.foregroundColor!.resolve({})!.computeLuminance();
        final bg = (style.backgroundColor?.resolve({}) ?? colors.bg)
            .computeLuminance();
        final ratio = text > bg
            ? (text + 0.05) / (bg + 0.05)
            : (bg + 0.05) / (text + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5));
        expect(tester.getSize(finder).shortestSide, greaterThanOrEqualTo(48));
      }

      for (final page in [2, 3, 2, 1]) {
        await _goToPage(tester, page);
        expect(_searchTitles(tester), titlesFor(page));
      }
      for (var page = 2; page <= 8; page++) {
        await _goToPage(tester, page);
      }
      expect(_searchTitles(tester), ['Hilang 51']);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton &&
                    widget.tooltip == 'Halaman berikutnya',
              ),
            )
            .onPressed,
        isNull,
      );
      expect(api.requests, hasLength(3));
    });
  }

  testWidgets('endpoint tunggal memakai halaman server dan filter reset ke 1', (
    tester,
  ) async {
    await _setViewport(tester, const Size(390, 2000));
    final api = _ReportApi();
    addTearDown(api.dio.close);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    api.requests.clear();

    await _openFilter(tester);
    await tester.tap(find.text('Hilang'));
    await tester.tap(find.text('Dompet'));
    await _applyFilter(tester);
    for (final page in [1, 2, 3]) {
      if (page > 1) await _goToPage(tester, page);
      expect(_searchTitles(tester), [
        for (var i = (page - 1) * 10 + 1; i <= page * 10; i++) 'Hilang $i',
      ]);
    }
    expect(api.requests.map((r) => r.path), List.filled(3, '/lost-reports'));
    expect(api.requests.map((r) => r.queryParameters), [
      for (final page in [1, 2, 3])
        {
          'page': page,
          'per_page': 10,
          'category': 'dompet',
          'status': 'pending',
        },
    ]);

    await tester.enterText(find.byType(TextField), 'khusus');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(api.requests.last.queryParameters['page'], 1);
    expect(api.requests.last.queryParameters['search'], 'khusus');
    expect(_searchTitles(tester), ['Hilang 1', 'Hilang 2', 'Hilang 3']);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    await _goToPage(tester, 3);
    await _openFilter(tester);
    await tester.tap(find.text('Ditemukan'));
    await _applyFilter(tester);
    expect(api.requests.last.path, '/found-reports');
    expect(api.requests.last.queryParameters['page'], 1);
    expect(_searchTitles(tester).first, 'Temuan 1');
  });

  testWidgets(
    'filter gedung membagi hasil setelah menyaring endpoint tunggal',
    (tester) async {
      await _setViewport(tester, const Size(390, 2000));
      final api = _ReportApi();
      addTearDown(api.dio.close);
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      api.requests.clear();

      await _openFilter(tester);
      await tester.tap(find.text('Hilang'));
      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Laboratorium').last);
      await tester.pumpAndSettle();
      await _applyFilter(tester);

      expect(_searchTitles(tester), [
        for (var rank = 2; rank <= 20; rank += 2) 'Hilang $rank',
      ]);
      expect(
        api.requests.map((request) => request.path),
        List.filled(6, '/lost-reports'),
      );
      expect(api.requests.map((request) => request.queryParameters['page']), [
        1,
        2,
        3,
        4,
        5,
        6,
      ]);
      expect(
        api.requests.every(
          (request) => !request.queryParameters.containsKey('building_id'),
        ),
        true,
      );
      await _goToPage(tester, 3);
      expect(_searchTitles(tester), [
        for (var rank = 42; rank <= 50; rank += 2) 'Hilang $rank',
      ]);
      expect(api.requests, hasLength(6));

      await _openFilter(tester);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('Laboratorium').hitTestable(), findsNothing);
      await _applyFilter(tester);
      expect(_searchTitles(tester).take(2), ['Temuan 1', 'Hilang 1']);
    },
  );

  testWidgets('respons lama diabaikan sebelum debounce kata kunci selesai', (
    tester,
  ) async {
    await _setViewport(tester, const Size(390, 1200));
    final initial = Completer<void>();
    final api = _ReportApi(pauseInitialSearch: initial);
    addTearDown(api.dio.close);
    await tester.pumpWidget(_app(api));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.requests, hasLength(2));

    await tester.enterText(find.byType(TextField), 'khusus');
    initial.complete();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ReportCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(api.requests, hasLength(2));

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(_searchTitles(tester), [
      for (var i = 1; i <= 3; i++) ...['Temuan $i', 'Hilang $i'],
    ]);
    expect(api.requests, hasLength(4));
  });
}
