import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/utils/report_filters.dart';

void main() {
  group('ReportsTab klasifikasi status', () {
    test('Aktif hanya pending + claimed', () {
      expect(ReportsTab.aktif.includes('pending'), isTrue);
      expect(ReportsTab.aktif.includes('claimed'), isTrue);
      expect(ReportsTab.aktif.includes('returned'), isFalse);
      expect(ReportsTab.aktif.includes('closed'), isFalse);
    });

    test('Selesai hanya returned + closed', () {
      expect(ReportsTab.selesai.includes('returned'), isTrue);
      expect(ReportsTab.selesai.includes('closed'), isTrue);
      expect(ReportsTab.selesai.includes('pending'), isFalse);
      expect(ReportsTab.selesai.includes('claimed'), isFalse);
    });

    test('Semua menerima status apa pun', () {
      for (final s in ['pending', 'claimed', 'returned', 'closed']) {
        expect(ReportsTab.semua.includes(s), isTrue);
      }
    });
  });

  group('SearchCriteria pencocokan filter', () {
    final base = DateTime(2024, 5, 10, 14, 30);

    test('kosong mencocokkan semua', () {
      final c = SearchCriteria();
      expect(c.isEmpty, isTrue);
      expect(
        c.matches(category: 'dompet', status: 'pending', date: base),
        isTrue,
      );
    });

    test('jenis menyaring hilang/ditemukan', () {
      final onlyLost = SearchCriteria(jenis: 'hilang');
      expect(onlyLost.allowsLost, isTrue);
      expect(onlyLost.allowsFound, isFalse);

      final onlyFound = SearchCriteria(jenis: 'ditemukan');
      expect(onlyFound.allowsLost, isFalse);
      expect(onlyFound.allowsFound, isTrue);

      expect(SearchCriteria().allowsLost && SearchCriteria().allowsFound, isTrue);
    });

    test('kategori: multi-pilih, tidak ada yang cocok → gagal', () {
      final c = SearchCriteria(categories: {'dompet', 'buku'});
      expect(c.matches(category: 'buku', status: 'pending', date: base), isTrue);
      expect(
        c.matches(category: 'elektronik', status: 'pending', date: base),
        isFalse,
      );
    });

    test('status harus sama persis', () {
      final c = SearchCriteria(status: 'claimed');
      expect(c.matches(category: 'buku', status: 'claimed', date: base), isTrue);
      expect(c.matches(category: 'buku', status: 'pending', date: base), isFalse);
    });

    test('gedung null pada filter berarti semua gedung', () {
      final c = SearchCriteria();
      expect(
        c.matches(
            category: 'buku', status: 'pending', buildingId: null, date: base),
        isTrue,
      );

      final b = SearchCriteria(buildingId: 'b1');
      expect(
        b.matches(
            category: 'buku', status: 'pending', buildingId: 'b1', date: base),
        isTrue,
      );
      expect(
        b.matches(
            category: 'buku', status: 'pending', buildingId: 'b2', date: base),
        isFalse,
      );
      expect(
        b.matches(category: 'buku', status: 'pending', buildingId: null,
            date: base),
        isFalse,
      );
    });

    test('rentang tanggal inklusif per hari', () {
      final c = SearchCriteria(
        dateRange: DateTimeRange(
          start: DateTime(2024, 5, 10),
          end: DateTime(2024, 5, 12),
        ),
      );
      // Jam diabaikan: 00:00 dan 23:59 pada hari terakhir tetap cocok.
      expect(c.matchesDate(DateTime(2024, 5, 10, 0, 1)), isTrue);
      expect(c.matchesDate(DateTime(2024, 5, 12, 23, 59)), isTrue);
      expect(c.matchesDate(DateTime(2024, 5, 9, 23, 59)), isFalse);
      expect(c.matchesDate(DateTime(2024, 5, 13, 0, 0)), isFalse);
    });

    test('isEmpty false bila ada filter', () {
      expect(SearchCriteria(jenis: 'hilang').isEmpty, isFalse);
      expect(SearchCriteria(categories: {'buku'}).isEmpty, isFalse);
      expect(SearchCriteria(status: 'pending').isEmpty, isFalse);
      expect(SearchCriteria(buildingId: 'b1').isEmpty, isFalse);
      expect(
        SearchCriteria(
          dateRange: DateTimeRange(
            start: DateTime(2024, 1, 1),
            end: DateTime(2024, 1, 2),
          ),
        ).isEmpty,
        isFalse,
      );
    });
  });

  group('reportTimeline', () {
    test('pending hanya langkah pertama tercapai', () {
      final steps = reportTimeline('pending');
      expect(steps.map((s) => s.label), ['Dilaporkan', 'Diklaim', 'Diserahkan']);
      expect(steps.map((s) => s.reached), [true, false, false]);
    });

    test('claimed dua langkah tercapai', () {
      final steps = reportTimeline('claimed');
      expect(steps.map((s) => s.reached), [true, true, false]);
    });

    test('returned semua tercapai', () {
      final steps = reportTimeline('returned');
      expect(steps.map((s) => s.reached), [true, true, true]);
    });

    test('closed memakai jalur ditutup', () {
      final steps = reportTimeline('closed');
      expect(steps.map((s) => s.label), ['Dilaporkan', 'Ditutup']);
    });
  });
}
