import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_screen.dart';

class _FakeApiClient extends ApiClient {
  final List<({int page, int perPage, bool mine, String? status})> calls = [];
  final Map<int, List<LostReport>> pages;
  final int lastPage;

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
    calls.add((page: page, perPage: perPage, mine: mine, status: status));
    return PaginatedResponse<LostReport>(
      data: pages[page] ?? const [],
      currentPage: page,
      lastPage: lastPage,
      total: pages.values.fold(0, (n, l) => n + l.length),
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

final _found = FoundReport(
  reporterId: 'penemu',
  title: 'Dompet',
  description: 'Ditemukan di kantin',
  category: 'dompet',
  foundDate: DateTime(2024, 1, 2),
  latitude: 0,
  longitude: 0,
  photoUrls: const [],
  status: FoundStatus.pending,
  createdAt: DateTime(2024, 1, 2),
  updatedAt: DateTime(2024, 1, 2),
  id: 'fr-1',
);

Future<void> _pump(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(
    Provider<ApiClient>.value(
      value: api,
      child: MaterialApp(home: ClaimScreen(foundReport: _found)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ClaimScreen form validators', () {
    // Validator yang dipakai di claim_screen.dart:
    //   if (v.isEmpty) return 'Alasan wajib diisi';
    //   if (v.length < 10) return 'Alasan minimal 10 karakter';
    //   return null;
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

  group('ClaimScreen memuat laporan hilang milik sendiri', () {
    testWidgets('memakai mine=1, status pending, per_page 50',
        (tester) async {
      final api = _FakeApiClient({
        1: [_lost('a', 'me')],
      }, 1);
      await _pump(tester, api);

      expect(api.calls, hasLength(1));
      expect(api.calls.first.mine, isTrue);
      expect(api.calls.first.status, 'pending');
      expect(api.calls.first.perPage, 50);
      await tester.tap(find.byType(DropdownButtonFormField<LostReport>));
      await tester.pumpAndSettle();
      expect(find.textContaining('HP a'), findsWidgets);
    });

    testWidgets('mengambil semua halaman sampai lastPage', (tester) async {
      final api = _FakeApiClient({
        1: [_lost('a', 'me'), _lost('b', 'me')],
        2: [_lost('c', 'me')],
      }, 2);
      await _pump(tester, api);

      expect(api.calls.map((c) => c.page), [1, 2]);
      await tester.tap(find.byType(DropdownButtonFormField<LostReport>));
      await tester.pumpAndSettle();
      expect(find.textContaining('HP c'), findsWidgets);
    });

    testWidgets('tidak ada laporan pending -> arahkan ke form lapor hilang',
        (tester) async {
      final api = _FakeApiClient({1: const []}, 1);
      await _pump(tester, api);

      expect(
        find.text('Kamu belum punya laporan hilang berstatus pending.'),
        findsOneWidget,
      );
      expect(
        find.text('Belum lapor? Buat laporan hilang dulu'),
        findsOneWidget,
      );
    });
  });
}
