import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/chat/conversation_list_screen.dart';
import 'package:campus_lostfound_mobile/widgets/app_logo.dart';
import 'package:campus_lostfound_mobile/widgets/figcraft_components.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_form_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';
import 'package:campus_lostfound_mobile/widgets/chat_report_reference.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    final fonts = FontLoader('Plus Jakarta Sans');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(
        rootBundle.load(
          'assets/images/google_fonts/PlusJakartaSans-$weight.ttf',
        ),
      );
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  const reference = ConversationReport(
    id: 'report-one',
    isLost: false,
    title: 'Dompet kulit cokelat dengan kartu mahasiswa',
    code: 'FND-261101-01',
    location: 'Gedung Sekolah A, ruang 204',
  );
  test(
    'Conversation reads server item context and tolerates older responses',
    () {
      final conversation = Conversation.fromJson({
        'id': 'c',
        'report_context': {
          'id': 'r',
          'type': 'lost',
          'title': 'Dompet',
          'code': 'LST-01',
          'location_name': 'Kantin',
          'photo_url': 'https://example.test/item.jpg',
        },
      });
      expect(conversation.reportContext?.id, 'r');
      expect(conversation.reportContext?.isLost, isTrue);
      expect(
        conversation.reportContext?.photoUrl,
        'https://example.test/item.jpg',
      );
      expect(Conversation.fromJson({'id': 'old'}).reportContext, isNull);
      expect(
        Conversation.fromJson({
          'report_context': {'id': 'r', 'type': 'wrong', 'title': 'x'},
        }).reportContext,
        isNull,
      );
    },
  );

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    double width = 390,
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ApiClient();
    api.dio.interceptors.clear();
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path.endsWith('-reports')) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'data': [
                    for (final status in ['pending', 'claimed', 'returned'])
                      {
                        'id': options.path + status,
                        'reporter_id': 'other',
                        'title': status + options.path,
                        'status': status,
                        'category': 'dompet',
                        'description': 'fixture',
                      },
                  ],
                  'current_page': 1,
                  'last_page': 1,
                  'total': 3,
                },
              ),
            );
          } else if (options.path == '/conversations') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: [
                  {
                    'id': 'conversation-one',
                    'claim_id': 'claim-one',
                    'other_user': {'id': 'other', 'name': 'Pelapor'},
                    'report_context': {
                      'id': 'report-one',
                      'type': 'found',
                      'title': reference.title,
                      'code': reference.code,
                      'location_name': reference.location,
                    },
                  },
                ],
              ),
            );
          } else if (options.path == '/claims/claim-one') {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'id': 'claim-one',
                  'claimant_id': 'other',
                  'status': 'pending',
                  'reason': 'Cocok',
                  'found_report': {
                    'id': 'report-one',
                    'reporter_id': 'user-one',
                    'title': reference.title,
                  },
                },
              ),
            );
          } else {
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: []),
            );
          }
        },
      ),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          Provider<ChatService>(
            create: (_) => ChatService(api),
            dispose: (_, service) => service.dispose(),
          ),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(api)..updateUser(User(id: 'user-one')),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: RepaintBoundary(
            key: const ValueKey('capture-followup'),
            child: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 390.0]) {
    testWidgets('Chat item card fits long text at $width, 160% text', (
      tester,
    ) async {
      var opened = false;
      await pump(
        tester,
        Scaffold(
          body: SafeArea(
            child: ChatReportReferenceCard(
              reference: reference,
              onTap: () => opened = true,
            ),
          ),
        ),
        width: width,
        scale: 1.6,
      );
      expect(find.text(reference.title), findsOneWidget);
      expect(find.text('Ditemukan'), findsOneWidget);
      expect(find.text(reference.code!), findsOneWidget);
      await tester.tap(find.byType(ChatReportReferenceCard));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Chat displays its server-provided item reference', (
    tester,
  ) async {
    await pump(
      tester,
      ChatScreen(
        reportContext: reference,
        conversationId: 'conversation-one',
        otherUser: User(id: 'other', name: 'Pelapor'),
      ),
    );
    expect(find.byType(ChatReportReferenceCard), findsOneWidget);
    expect(find.text(reference.title), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('UI_SCREENSHOTS')) {
      await expectLater(
        find.byKey(const ValueKey('capture-followup')),
        matchesGoldenFile('../build/ui-review/chat-followup.png'),
      );
    }
    // Closing chat flushes the read PATCH. Let the Dio fixture settle.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Plus opens unified form directly with report type toggle', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => IconButton(
            tooltip: 'Buat laporan',
            icon: const Icon(Icons.add),
            onPressed: () => openReportForm(context),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Buat laporan'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportFormScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Hilang'), findsWidgets);
    expect(find.text('Ditemukan'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Filter sheet has type/category/date and no status control', (
    tester,
  ) async {
    await pump(tester, const SearchScreen());
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Status'), findsNothing);
    expect(find.byType(RadioListTile<String?>), findsNothing);
    expect(find.text('Jenis'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Rentang Tanggal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Search hides claimed and finished items even if returned by API',
    (tester) async {
      await pump(tester, const SearchScreen());
      await tester.enterText(find.byType(TextField), 'dompet');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('pending/lost-reports'), findsOneWidget);
      expect(find.text('pending/found-reports'), findsOneWidget);
      expect(find.text('claimed/lost-reports'), findsNothing);
      expect(find.text('claimed/found-reports'), findsNothing);
      expect(find.text('returned/lost-reports'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Home loads bundled logo with real asset decoding', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: const HomeScreen(),
        bottomNavigationBar: AppBottomNav(
          selectedIndex: 0,
          onSelect: (_) {},
          onReport: () {},
        ),
      ),
    );
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Polines · Lost&Found'), findsNothing);
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('UI_SCREENSHOTS')) {
      await expectLater(
        find.byKey(const ValueKey('capture-followup')),
        matchesGoldenFile('../build/ui-review/home-followup.png'),
      );
    }
  });

  testWidgets('Conversation list passes API item context to chat', (
    tester,
  ) async {
    await pump(tester, const ConversationListScreen());
    await tester.tap(find.text('Pelapor'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text(reference.title), findsOneWidget);
    expect(find.text('Cocok'), findsOneWidget);
    expect(find.byTooltip('Detail Claim'), findsOneWidget);
    expect(
      tester.widget<ChatScreen>(find.byType(ChatScreen)).claimId,
      'claim-one',
    );
    expect(tester.takeException(), isNull);
  });
}
