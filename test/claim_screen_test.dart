import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_screen.dart';

class _FakeApiClient extends ApiClient {
  final List<dynamic> calls = [];
  final Map<int, List<dynamic>> pages;
  final int lastPage;
  Claim? lastClaimSubmitted;

  _FakeApiClient(this.pages, this.lastPage);

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    calls.add({
      'type': 'lost',
      'page': page,
      'perPage': perPage,
      'mine': mine,
      'status': status
    });
    final data = pages[page]?.whereType<LostReport>().toList() ?? [];
    return PaginatedResponse<LostReport>(
      data: data,
      currentPage: page,
      lastPage: lastPage,
      total: pages.values.fold(0, (n, l) => n + l.length),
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
    calls.add({
      'type': 'found',
      'page': page,
      'perPage': perPage,
      'mine': mine,
      'status': status
    });
    final data = pages[page]?.whereType<FoundReport>().toList() ?? [];
    return PaginatedResponse<FoundReport>(
      data: data,
      currentPage: page,
      lastPage: lastPage,
      total: pages.values.fold(0, (n, l) => n + l.length),
    );
  }

  @override
  Future<Claim> createClaim(Claim data) async {
    lastClaimSubmitted = data;
    return Claim(
      id: 'claim-1',
      lostReportId: data.lostReportId,
      foundReportId: data.foundReportId,
      reason: data.reason,
      status: ClaimStatus.pending,
    );
  }
}

LostReport _lost(String id, String reporterId, {String status = 'pending'}) =>
    LostReport(
      id: id,
      reporterId: reporterId,
      title: 'HP $id',
      description: 'Hilang di kelas',
      category: 'elektronik',
      lostDate: DateTime(2024, 1, 2),
      latitude: 0,
      longitude: 0,
      photoUrls: const [],
      status: status == 'pending' ? ReportStatus.pending : ReportStatus.claimed,
      createdAt: DateTime(2024, 1, 2),
      updatedAt: DateTime(2024, 1, 2),
    );

FoundReport _found(String id, String reporterId,
        {String status = 'pending'}) =>
    FoundReport(
      id: id,
      reporterId: reporterId,
      title: 'Dompet $id',
      description: 'Ditemukan di kantin',
      category: 'dompet',
      foundDate: DateTime(2024, 1, 2),
      latitude: 0,
      longitude: 0,
      photoUrls: const [],
      status: status == 'pending' ? FoundStatus.pending : FoundStatus.claimed,
      createdAt: DateTime(2024, 1, 2),
      updatedAt: DateTime(2024, 1, 2),
    );

Future<void> _pumpFound(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(
    Provider<ApiClient>.value(
      value: api,
      child: MaterialApp(
          home: ClaimScreen.forFoundReport(_found('fr-1', 'penemu'))),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpLost(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(
    Provider<ApiClient>.value(
      value: api,
      child:
          MaterialApp(home: ClaimScreen.forLostReport(_lost('lr-1', 'pemilik'))),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ClaimScreen form validators', () {
    String? reasonValidator(String? value) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) return 'Alasan wajib diisi';
      if (v.length < 10) return 'Alasan minimal 10 karakter';
      return null;
    }

    test('alasan kosong ditolak', () {
      expect(reasonValidator(''), 'Alasan wajib diisi');
      expect(reasonValidator('   '), 'Alasan wajib diisi');
      expect(reasonValidator(null), 'Alasan wajib diisi');
    });

    test('alasan < 10 karakter ditolak', () {
      expect(reasonValidator('pendek'), 'Alasan minimal 10 karakter');
      expect(reasonValidator('123456789'), 'Alasan minimal 10 karakter');
    });

    test('alasan >= 10 karakter diterima', () {
      expect(reasonValidator(' Barang ini milik saya, ciri-cirinya cocok '),
          isNull);
    });
  });

  group('ClaimScreen target laporan temuan (switch OFF)', () {
    testWidgets('tidak request daftar laporan, payload hanya found_report_id',
        (tester) async {
      final api = _FakeApiClient({}, 0);
      await _pumpFound(tester, api);

      expect(api.calls, isEmpty);

      await tester.enterText(
          find.byType(TextFormField), 'Ini barang saya, ada goresan');
      await tester.tap(find.text('Kirim Pengajuan Claim'));
      await tester.pumpAndSettle();

      expect(api.lastClaimSubmitted, isNotNull);
      expect(api.lastClaimSubmitted!.foundReportId, 'fr-1');
      expect(api.lastClaimSubmitted!.lostReportId, isNull);
    });
  });

  group('ClaimScreen target laporan temuan (switch ON)', () {
    testWidgets('switch ON + pilih laporan -> payload dua id', (tester) async {
      final api = _FakeApiClient({
        1: [_lost('a', 'me')],
      }, 1);
      await _pumpFound(tester, api);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(api.calls, hasLength(1));
      expect(api.calls.first['type'], 'lost');
      expect(api.calls.first['mine'], isTrue);
      expect(api.calls.first['status'], 'pending');
      expect(api.calls.first['perPage'], 50);

      await tester.tap(find.byType(DropdownButtonFormField<dynamic>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HP a • 02 Jan 2024').last);
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextFormField), 'Ini barang saya, ada goresan');
      await tester.tap(find.text('Kirim Pengajuan Claim'));
      await tester.pumpAndSettle();

      expect(api.lastClaimSubmitted, isNotNull);
      expect(api.lastClaimSubmitted!.foundReportId, 'fr-1');
      expect(api.lastClaimSubmitted!.lostReportId, 'a');
    });

    testWidgets('switch ON tanpa pilih -> validasi gagal', (tester) async {
      final api = _FakeApiClient({
        1: [_lost('a', 'me')],
      }, 1);
      await _pumpFound(tester, api);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextFormField), 'Ini barang saya, ada goresan');
      await tester.tap(find.text('Kirim Pengajuan Claim'));
      await tester.pumpAndSettle();

      expect(api.lastClaimSubmitted, isNull);
      expect(find.text('Wajib pilih laporan atau matikan tautan'),
          findsOneWidget);
    });

    testWidgets('daftar kosong -> pesan info, tombol kirim tetap aktif',
        (tester) async {
      final api = _FakeApiClient({1: const []}, 1);
      await _pumpFound(tester, api);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(
          find.text('Kamu belum punya laporan hilang berstatus pending.'),
          findsOneWidget);

      // Tombol kirim aktif (switch bisa dimatikan)
      final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Kirim Pengajuan Claim'));
      expect(button.onPressed, isNotNull);
    });
  });

  group('ClaimScreen target laporan hilang', () {
    testWidgets('payload hanya lost_report_id, switch memuat laporan temuan',
        (tester) async {
      final api = _FakeApiClient({}, 0);
      await _pumpLost(tester, api);

      expect(api.calls, isEmpty);

      await tester.enterText(
          find.byType(TextFormField), 'Saya menemukan barang ini');
      await tester.tap(find.text('Kirim Pengajuan Claim'));
      await tester.pumpAndSettle();

      expect(api.lastClaimSubmitted, isNotNull);
      expect(api.lastClaimSubmitted!.lostReportId, 'lr-1');
      expect(api.lastClaimSubmitted!.foundReportId, isNull);
    });

    testWidgets('switch ON memuat getFoundReports', (tester) async {
      final api = _FakeApiClient({
        1: [_found('f1', 'me')],
      }, 1);
      await _pumpLost(tester, api);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(api.calls, hasLength(1));
      expect(api.calls.first['type'], 'found');
      expect(api.calls.first['mine'], isTrue);
      expect(api.calls.first['status'], 'pending');
    });
  });
}
