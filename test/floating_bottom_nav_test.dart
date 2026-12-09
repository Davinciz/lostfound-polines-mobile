import 'dart:ui' as ui;

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/main_tab_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/lost_report_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_form_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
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
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

const _captureKey = ValueKey('tab-shell-pixels');
const _size = Size(320, 440);
const _safeBottom = 24.0;
const _reportCount = 12;
const _chatCount = 18;

final _nav = find.byType(AppBottomNav);
final _stadium = find.descendant(
  of: _nav,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is ShapeDecoration &&
        (widget.decoration as ShapeDecoration).shadows?.isNotEmpty == true,
  ),
);

Future<void> _pumpShell(
  WidgetTester tester, {
  ThemeData? theme,
  int initialIndex = 0,
  int reportCount = _reportCount,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _size;
  tester.view.padding = const FakeViewPadding(top: 20, bottom: _safeBottom);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);

  final api = ApiClient();
  Map<String, Object> reportsPage(RequestOptions request, int count) {
    final page = request.queryParameters['page'] as int;
    final perPage = request.queryParameters['per_page'] as int;
    final first = (page - 1) * perPage + 1;
    return {
      'data': [
        for (
          var index = first;
          index < first + perPage && index <= count;
          index++
        )
          {
            'id': 'lost-$index',
            'reporter_id': 'other',
            'title': 'Dompet $index',
            'status': 'pending',
            'created_at': DateTime.utc(
              2026,
              11,
              30,
              0,
              -index,
            ).toIso8601String(),
          },
      ],
      'current_page': page,
      'last_page': count == 0 ? 1 : (count / perPage).ceil(),
      'total': count,
    };
  }

  api.dio.interceptors
    ..clear()
    ..add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final data = switch (request.path) {
            '/lost-reports' => reportsPage(request, reportCount),
            '/found-reports' => reportsPage(request, 0),
            '/conversations' => [
              for (var index = 1; index <= _chatCount; index++)
                {
                  'id': 'chat-$index',
                  'other_user': {'id': 'user-$index', 'name': 'Pelapor $index'},
                  'unread_count': index == 1 ? 3 : 0,
                  'is_archived': request.queryParameters['archived'] == 1,
                },
            ],
            _ => [],
          };
          handler.resolve(Response(requestOptions: request, data: data));
        },
      ),
    );
  final auth = AuthProvider(api)
    ..updateUser(User(id: 'me', name: 'Mahasiswa Polines'));
  final badge = UnreadBadgeNotifier(
    loadConversations: api.getConversations,
    isSessionActive: () => true,
  )..startSession();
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
  final chat = ChatService(api);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    chat.dispose();
    fcm.dispose();
    badge.dispose();
    auth.dispose();
    api.dio.close();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: badge),
        Provider<FcmService>.value(value: fcm),
        Provider<ChatService>.value(value: chat),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        home: RepaintBoundary(
          key: _captureKey,
          child: MainTabScreen(initialIndex: initialIndex),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapSlot(WidgetTester tester, String tooltip) async {
  await tester.tap(
    find.descendant(of: _nav, matching: find.byTooltip(tooltip)),
  );
  await tester.pumpAndSettle();
}

Future<void> _popRoute(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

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
    lessThanOrEqualTo(tester.getRect(_stadium).top - 10),
  );
}

Future<List<Color>?> _pixels(WidgetTester tester, List<Offset> points) =>
    tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_captureKey),
      );
      final image = await boundary.toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (final point in points)
            Color(
              (bytes.getUint32(
                        4 * (point.dy.toInt() * image.width + point.dx.toInt()),
                      ) >>
                      8) |
                  0xFF000000,
            ),
        ];
      } finally {
        image.dispose();
      }
    });

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  for (final dark in [false, true]) {
    testWidgets(
      'kapsul dan piksel di sekitarnya pada tema ${dark ? 'Gelap' : 'Terang'}',
      (tester) async {
        await _pumpShell(
          tester,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          initialIndex: 1,
        );
        final shell = tester.widget<Scaffold>(
          find
              .descendant(
                of: find.byType(MainTabScreen),
                matching: find.byType(Scaffold),
              )
              .first,
        );
        expect(shell.bottomNavigationBar, isNull);
        expect(shell.body, isA<Stack>());
        expect(
          find.ancestor(of: _nav, matching: find.byType(Positioned)),
          findsOneWidget,
        );
        expect(tester.getRect(find.byType(IndexedStack)).bottom, _size.height);

        final bounds = tester.getRect(_stadium);
        expect(bounds.left, inInclusiveRange(16, 20));
        expect(_size.width - bounds.right, inInclusiveRange(16, 20));
        expect(
          _size.height - _safeBottom - bounds.bottom,
          inInclusiveRange(8, 12),
        );
        final decoration =
            tester.widget<DecoratedBox>(_stadium).decoration as ShapeDecoration;
        final fill = dark ? const Color(0xFF18181B) : Colors.white;
        expect(decoration.color, fill);
        expect(decoration.shape, isA<StadiumBorder>());
        expect(
          (decoration.shape as StadiumBorder).side,
          BorderSide(
            color: dark ? const Color(0xFF2E2E2E) : const Color(0xFFE2E8F0),
          ),
        );
        final shadows = decoration.shadows!;
        expect(
          shadows.map((shadow) => shadow.color.a),
          dark ? [0.55] : [0.12, 0.06],
        );
        expect(
          shadows.map((shadow) => shadow.blurRadius),
          dark ? [22.0] : [20.0, 4.0],
        );
        expect(
          shadows.map((shadow) => shadow.offset),
          dark
              ? [const Offset(0, 8)]
              : [const Offset(0, 8), const Offset(0, 2)],
        );

        final search = find.byType(SearchScreen);
        final background = AppColors.of(tester.element(search)).bg;
        expect(
          find.widgetWithText(ReportCard, 'Dompet 1').hitTestable(),
          findsOneWidget,
        );
        // The sampled points outside the pill sit over the report gradient.
        final cardSurface = dark ? const Color(0xFF1E1E22) : Colors.white;
        final overResults = await _pixels(tester, [
          Offset(bounds.center.dx, bounds.top + 4),
          Offset(bounds.center.dx, bounds.top - 2),
          Offset(bounds.left + 2, bounds.top + 2),
        ]);
        expect(overResults, [fill, cardSurface, cardSurface]);

        await _scrollToEnd(tester, _verticalScrollWithin(search));
        _expectAboveNav(tester, find.widgetWithText(TextButton, '2'));
        // At the end, the bottom clearance shows the tab background beneath
        // the capsule. The test binding paints the offset shadow unblurred.
        final colors = (await _pixels(tester, [
          Offset(bounds.center.dx, bounds.top + 4),
          Offset(bounds.center.dx, bounds.top - 2),
          Offset(bounds.left + 2, bounds.top + 2),
          Offset(bounds.right - 2, bounds.bottom - 2),
          Offset(4, bounds.center.dy),
          Offset(_size.width - 4, bounds.center.dy),
          Offset(bounds.center.dx, _size.height - 3),
          Offset(bounds.center.dx, bounds.bottom + 4),
        ]))!;
        expect(colors.take(7), [fill, ...List.filled(6, background)]);
        final shadowOverTab = Color.alphaBlend(shadows.first.color, background);
        expect(
          colors.last.toARGB32() & 0xff,
          closeTo(shadowOverTab.toARGB32() & 0xff, 1),
        );
      },
    );
  }

  testWidgets('tap dan drag menembus celah dan sudut kapsul ke daftar Chat', (
    tester,
  ) async {
    await _pumpShell(tester, initialIndex: 2);
    final scrollable = _verticalScrollWithin(
      find.byType(ConversationListScreen),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    final bounds = tester.getRect(_stadium);
    final gaps = [
      Offset(6, bounds.center.dy),
      Offset(_size.width - 6, bounds.center.dy),
      Offset(bounds.center.dx, bounds.top - 4),
      Offset(bounds.center.dx, bounds.bottom + 4),
      Offset(bounds.center.dx, _size.height - 3),
      Offset(bounds.left + 2, bounds.top + 2),
      Offset(bounds.right - 2, bounds.bottom - 2),
    ];
    for (final gap in gaps) {
      position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.dragFrom(gap, const Offset(0, -90));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0), reason: 'Titik $gap');
    }

    for (final gap in gaps) {
      position.jumpTo(320);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('conversation-chat-8'));
      position.jumpTo(position.pixels + tester.getCenter(row).dy - gap.dy);
      await tester.pumpAndSettle();
      expect(tester.getRect(row).contains(gap), isTrue);
      await tester.tapAt(gap);
      await tester.pumpAndSettle();
      expect(find.byType(ChatScreen), findsOneWidget, reason: 'Titik $gap');
      await _popRoute(tester);
    }
  });

  testWidgets(
    'kelima slot berfungsi dan konten terakhir empat tab bisa ditap',
    (tester) async {
      await _pumpShell(tester);
      final navButtons = find.descendant(
        of: _nav,
        matching: find.byType(IconButton),
      );
      expect(navButtons, findsNWidgets(5));
      expect(
        find.descendant(of: _nav, matching: find.text('3')),
        findsOneWidget,
      );
      final reportButton = tester.widget<IconButton>(navButtons.at(2));
      expect(
        reportButton.style?.backgroundColor?.resolve({}),
        AppColors.accentYellow,
      );
      await _tapSlot(tester, 'Buat laporan');
      expect(find.byType(ReportFormScreen), findsOneWidget);
      await _popRoute(tester);

      await _tapSlot(tester, 'Cari');
      final field = find.byType(TextField);
      expect(find.byType(SearchScreen), findsOneWidget);
      await tester.enterText(field, 'Dompet');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await _scrollToEnd(
        tester,
        _verticalScrollWithin(find.byType(SearchScreen)),
      );
      expect(
        find.widgetWithText(ReportCard, 'Dompet $_reportCount'),
        findsNothing,
      );
      final secondPage = find.widgetWithText(TextButton, '2');
      _expectAboveNav(tester, secondPage);
      await tester.tap(secondPage);
      await tester.pumpAndSettle();
      await _scrollToEnd(
        tester,
        _verticalScrollWithin(find.byType(SearchScreen)),
      );
      final lastResult = find.widgetWithText(
        ReportCard,
        'Dompet $_reportCount',
      );
      _expectAboveNav(tester, lastResult);
      await tester.tap(lastResult);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LostReportDetailScreen>(find.byType(LostReportDetailScreen))
            .report
            .id,
        'lost-$_reportCount',
      );
      await _popRoute(tester);

      await _tapSlot(tester, 'Chat');
      await _scrollToEnd(
        tester,
        _verticalScrollWithin(find.byType(ConversationListScreen)),
      );
      final lastChat = find.byKey(
        const ValueKey('conversation-chat-$_chatCount'),
      );
      _expectAboveNav(tester, lastChat);
      await tester.tap(lastChat);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).conversationId,
        'chat-$_chatCount',
      );
      await _popRoute(tester);

      await _tapSlot(tester, 'Profil');
      await _scrollToEnd(
        tester,
        _verticalScrollWithin(find.byType(ProfilScreen)),
      );
      final footer = find.textContaining('UPT Komputer & Kemahasiswaan');
      _expectAboveNav(tester, footer);
      final logout = find.text('Keluar');
      _expectAboveNav(tester, logout);
      await tester.tap(logout);
      await tester.pumpAndSettle();
      expect(find.text('Yakin ingin keluar dari aplikasi?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await _tapSlot(tester, 'Beranda');
      await _scrollToEnd(
        tester,
        _verticalScrollWithin(find.byType(HomeScreen)),
      );
      final lastReport = find.widgetWithText(FeedReportCard, 'Dompet 10');
      _expectAboveNav(tester, lastReport);
      await tester.tap(lastReport);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LostReportDetailScreen>(find.byType(LostReportDetailScreen))
            .report
            .id,
        'lost-10',
      );
    },
  );

  testWidgets('CTA Beranda mencapai atas kapsul pada viewport pendek', (
    tester,
  ) async {
    await _pumpShell(tester, reportCount: 0);
    await _scrollToEnd(tester, _verticalScrollWithin(find.byType(HomeScreen)));
    final action = find.widgetWithText(ElevatedButton, 'Buat Laporan');
    _expectAboveNav(tester, action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byType(ReportFormScreen), findsOneWidget);
  });

  testWidgets(
    'keyboard menyembunyikan kapsul dan hasil Cari memakai area tersisa',
    (tester) async {
      await _pumpShell(tester);
      await _tapSlot(tester, 'Cari');
      final field = find.byType(TextField);
      await tester.enterText(field, 'Dompet');
      await tester.pumpAndSettle();
      final results = find.byType(ListView);
      const closedClearance =
          _safeBottom + AppBottomNav.height + AppBottomNav.bottomGap + 12;
      expect(
        tester.widget<ListView>(results).padding,
        const EdgeInsets.fromLTRB(16, 16, 16, closedClearance),
      );

      const tabWidgets = {
        IndexedStack,
        HomeScreen,
        SearchScreen,
        ConversationListScreen,
        ProfilScreen,
      };
      final builds = <Type, int>{};
      var mainTabBuilds = 0;
      final previousHook = debugOnRebuildDirtyWidget;
      addTearDown(() => debugOnRebuildDirtyWidget = previousHook);
      debugOnRebuildDirtyWidget = (element, _) {
        final type = element.widget.runtimeType;
        if (tabWidgets.contains(type)) {
          builds.update(type, (count) => count + 1, ifAbsent: () => 1);
        }
        if (element.widget is MainTabScreen) mainTabBuilds++;
      };

      void expectTabBuildsAtMost(int limit, double inset) {
        for (final tab in tabWidgets) {
          expect(
            builds[tab] ?? 0,
            lessThanOrEqualTo(limit),
            reason: '$tab at keyboard inset $inset dp',
          );
        }
      }

      const insets = [10.0, 40.0, 140.0, 270.0, 140.0, 40.0, 10.0];
      for (final (frame, inset) in insets.indexed) {
        builds.clear();
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        tester.view.padding = FakeViewPadding(
          top: 20,
          bottom: inset < _safeBottom ? _safeBottom - inset : 0,
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(_nav, findsNothing);
        expect(
          tester.getRect(results).bottom,
          _size.height - inset - tester.view.padding.bottom,
        );
        expect(
          tester.widget<ListView>(results).padding,
          const EdgeInsets.all(16),
        );
        expectTabBuildsAtMost(frame == 0 ? 1 : 0, inset);
      }
      expect(
        tester.getBottomRight(field).dy,
        lessThan(_size.height - _safeBottom),
      );
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);

      builds.clear();
      tester.view.resetViewInsets();
      tester.view.padding = tester.view.viewPadding;
      await tester.pump(const Duration(milliseconds: 16));
      expectTabBuildsAtMost(1, 0);
      expect(_nav, findsOneWidget);
      expect(tester.getRect(results).bottom, _size.height);
      expect(
        tester.widget<ListView>(results).padding,
        const EdgeInsets.fromLTRB(16, 16, 16, closedClearance),
      );
      expect(mainTabBuilds, 0);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'Dompet');
    },
  );
}
