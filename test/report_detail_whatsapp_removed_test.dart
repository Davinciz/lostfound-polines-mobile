import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('report detail hides WhatsApp even when reporter shares number', (
    tester,
  ) async {
    final api = ApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'viewer'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          home: ReportDetailView(
            data: ReportDetailData(
              isLost: false,
              id: 'found-report',
              title: 'Dompet biru',
              code: 'FND-1',
              description: 'Deskripsi laporan',
              category: 'lainnya',
              eventDate: DateTime(2026, 11, 9),
              photoUrls: const [],
              status: 'pending',
              reporterId: 'reporter',
              reporter: User(
                id: 'reporter',
                name: 'Pelapor',
                whatsapp: '6281000000001',
                waVisible: true,
              ),
              latitude: 0,
              longitude: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.byTooltip('Chat'), findsOneWidget);
    expect(find.text('Ajukan Claim'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
