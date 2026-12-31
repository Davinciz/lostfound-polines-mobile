import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/utils/widgets.dart';

Color _textColor(WidgetTester tester) {
  final text = tester.widget<Text>(find.byType(Text));
  return text.style!.color!;
}

void main() {
  group('StatusBadge - status laporan (Design.md 2.4)', () {
    Future<Color> pump(WidgetTester tester, dynamic status) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: StatusBadge(status: status))),
      );
      return _textColor(tester);
    }

    testWidgets('pending -> label Pending, warna warning', (tester) async {
      expect(await pump(tester, ReportStatus.pending), AppColors.warning);
      expect(find.text('Pending'), findsOneWidget);
    });

    testWidgets('claimed -> label Claimed, warna primary', (tester) async {
      expect(await pump(tester, ReportStatus.claimed), AppColors.primary);
      expect(find.text('Claimed'), findsOneWidget);
    });

    testWidgets('returned -> label Returned, warna success', (tester) async {
      expect(await pump(tester, ReportStatus.returned), AppColors.success);
      expect(find.text('Returned'), findsOneWidget);
    });

    testWidgets('closed -> label Closed, warna neutral', (tester) async {
      expect(await pump(tester, ReportStatus.closed), AppColors.neutral);
      expect(find.text('Closed'), findsOneWidget);
    });
  });

  group('StatusBadge - status claim (Design.md 2.4)', () {
    Future<Color> pump(WidgetTester tester, String status) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatusBadge(status: status, kind: StatusKind.claim),
          ),
        ),
      );
      return _textColor(tester);
    }

    testWidgets('pending -> Menunggu, warning', (tester) async {
      expect(await pump(tester, 'pending'), AppColors.warning);
      expect(find.text('Menunggu'), findsOneWidget);
    });

    testWidgets('accepted -> Diterima, success', (tester) async {
      expect(await pump(tester, 'accepted'), AppColors.success);
      expect(find.text('Diterima'), findsOneWidget);
    });

    testWidgets('returned -> Diserahkan, success', (tester) async {
      expect(await pump(tester, 'returned'), AppColors.success);
      expect(find.text('Diserahkan'), findsOneWidget);
    });

    testWidgets('rejected -> Ditolak, danger', (tester) async {
      expect(await pump(tester, 'rejected'), AppColors.danger);
      expect(find.text('Ditolak'), findsOneWidget);
    });

    testWidgets('withdrawn -> Dibatalkan, neutral', (tester) async {
      expect(await pump(tester, 'withdrawn'), AppColors.neutral);
      expect(find.text('Dibatalkan'), findsOneWidget);
    });
  });

  group('ReportTypeLabel', () {
    testWidgets('hilang -> KEHILANGAN warning', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReportTypeLabel(isLost: true))),
      );
      expect(find.text('KEHILANGAN'), findsOneWidget);
      expect(_textColor(tester), AppColors.warning);
    });

    testWidgets('ditemukan -> MENEMUKAN success', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReportTypeLabel(isLost: false))),
      );
      expect(find.text('MENEMUKAN'), findsOneWidget);
      expect(_textColor(tester), AppColors.success);
    });
  });

  group('ReportCard render', () {
    testWidgets('menampilkan judul, label jenis, lokasi, badge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReportCard(
              title: 'Dompet hitam',
              isLost: true,
              status: FoundStatus.pending,
              locationName: 'Gedung A',
              createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Dompet hitam'), findsOneWidget);
      expect(find.text('KEHILANGAN'), findsOneWidget);
      expect(find.text('Gedung A'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
    });

    testWidgets('menampilkan kode laporan bila tersedia', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReportCard(
              title: 'Dompet hitam',
              code: 'LST-261015-0001',
              isLost: true,
              status: FoundStatus.pending,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('LST-261015-0001'), findsOneWidget);
    });

    testWidgets('lokasi kosong hanya menampilkan tanggal', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReportCard(
              title: 'Kunci',
              isLost: false,
              status: FoundStatus.returned,
              createdAt: DateTime(2026, 1, 9),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Kunci'), findsOneWidget);
      expect(find.text('Lokasi tidak diketahui'), findsNothing);
      expect(find.text('09 Jan 2026'), findsOneWidget);
    });
  });
}
