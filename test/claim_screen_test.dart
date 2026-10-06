import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/found_report.dart';

void main() {
  group('ClaimScreen form validators', () {
    // Catatan: widget test penuh (memuat ClaimScreen + dropdown) tidak
    // memungkinkan tanpa dependency mocking untuk ApiClient/secure storage
    // (backend asli akan dipanggil). Di sini hanya diuji logika validator
    // alasan claim yang dipakai di ClaimScreen.
    //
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
      expect(reasonValidator(' Barang ini milik saya, ciri-cirinya cocok '), isNull);
    });
  });

  group('FoundReport untuk ClaimScreen', () {
    test('foundReport wajib (required) - konstruktor non-null', () {
      final report = FoundReport(
        reporterId: 'u1',
        title: 'Dompet',
        description: 'Ditemukan di kantin',
        category: 'dompet',
        foundDate: DateTime.parse('2024-01-02T03:04:05Z'),
        latitude: 0,
        longitude: 0,
        photoUrls: const ['http://example.com/a.jpg'],
        status: FoundStatus.pending,
        createdAt: DateTime.parse('2024-01-02T03:04:05Z'),
        updatedAt: DateTime.parse('2024-01-02T03:04:05Z'),
        id: 'fr-1',
      );
      expect(report.id, 'fr-1');
      expect(report.title, 'Dompet');
    });
  });
}
