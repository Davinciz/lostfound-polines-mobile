import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';

/// Replikasi logika beranda (home_screen.dart) untuk menguji algoritma
/// gabungan + pengurutan created_at + filter tanpa memanggil ApiClient/backend.
///
/// Catatan: widget test penuh HomeScreen tidak memungkinkan tanpa mocking
/// ApiClient/secure storage karena initState langsung memanggil endpoint.
/// Algoritma diuji di sini secara terpisah dengan model publik.
enum _HomeFilter { all, lost, found }

class _HomeItem {
  final String id;
  final DateTime createdAt;
  final bool isLost;
  final String title;
  const _HomeItem({
    required this.id,
    required this.createdAt,
    required this.isLost,
    required this.title,
  });
}

List<_HomeItem> _buildAndSort(List<LostReport> lost, List<FoundReport> found,
    _HomeFilter filter) {
  final all = <_HomeItem>[
    ...lost.map((r) => _HomeItem(
          id: r.id,
          createdAt: r.createdAt,
          isLost: true,
          title: r.title,
        )),
    ...found.map((r) => _HomeItem(
          id: r.id,
          createdAt: r.createdAt,
          isLost: false,
          title: r.title,
        )),
  ];
  all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  switch (filter) {
    case _HomeFilter.lost:
      return all.where((i) => i.isLost).toList();
    case _HomeFilter.found:
      return all.where((i) => !i.isLost).toList();
    case _HomeFilter.all:
      return all;
  }
}

void main() {
  group('Beranda gabungan + urut + filter', () {
    final baseLost = <String, dynamic>{
      'id': 'lr-1',
      'reporter_id': 'u1',
      'title': 'Dompet hilang',
      'description': 'Hilang di kantin',
      'category': 'dompet',
      'lost_date': '2024-01-02T03:04:05Z',
      'photo_urls': <String>[],
      'status': 'pending',
      'created_at': '2024-01-02T03:04:05Z',
      'updated_at': '2024-01-02T03:04:05Z',
    };
    final baseFound = <String, dynamic>{
      'id': 'fr-1',
      'reporter_id': 'u2',
      'title': 'Dompet ditemukan',
      'description': 'Ditemukan di kantin',
      'category': 'dompet',
      'found_date': '2024-01-02T03:04:05Z',
      'photo_urls': <String>[],
      'status': 'pending',
      'created_at': '2024-01-02T03:04:05Z',
      'updated_at': '2024-01-02T03:04:05Z',
    };

    LostReport lostAt(String id, String createdAtIso) =>
        LostReport.fromJson(Map<String, dynamic>.from(baseLost)
          ..['id'] = id
          ..['created_at'] = createdAtIso);
    FoundReport foundAt(String id, String createdAtIso) =>
        FoundReport.fromJson(Map<String, dynamic>.from(baseFound)
          ..['id'] = id
          ..['created_at'] = createdAtIso);

    test('Semua: gabung lost+found, urut created_at terbaru', () {
      final lost = [
        lostAt('lr-old', '2024-01-01T00:00:00Z'),
        lostAt('lr-new', '2024-03-01T00:00:00Z'),
      ];
      final found = [
        foundAt('fr-mid', '2024-02-01T00:00:00Z'),
      ];
      final items = _buildAndSort(lost, found, _HomeFilter.all);

      expect(items.length, 3);
      // Terbaru di depan.
      expect(items[0].id, 'lr-new');
      expect(items[1].id, 'fr-mid');
      expect(items[2].id, 'lr-old');
    });

    test('Filter Hilang: hanya lost', () {
      final lost = [lostAt('lr-1', '2024-01-01T00:00:00Z')];
      final found = [foundAt('fr-1', '2024-02-01T00:00:00Z')];
      final items = _buildAndSort(lost, found, _HomeFilter.lost);

      expect(items.length, 1);
      expect(items.every((i) => i.isLost), isTrue);
      expect(items.first.id, 'lr-1');
    });

    test('Filter Ditemukan: hanya found', () {
      final lost = [lostAt('lr-1', '2024-01-01T00:00:00Z')];
      final found = [foundAt('fr-1', '2024-02-01T00:00:00Z')];
      final items = _buildAndSort(lost, found, _HomeFilter.found);

      expect(items.length, 1);
      expect(items.every((i) => !i.isLost), isTrue);
      expect(items.first.id, 'fr-1');
    });

    test('Sumber hilang kosong tetap tampilkan found', () {
      final items = _buildAndSort([], [foundAt('fr-1', '2024-02-01T00:00:00Z')],
          _HomeFilter.all);
      expect(items.length, 1);
      expect(items.first.isLost, isFalse);
    });

    test('Sumber ditemukan kosong tetap tampilkan lost', () {
      final items = _buildAndSort([lostAt('lr-1', '2024-02-01T00:00:00Z')], [],
          _HomeFilter.all);
      expect(items.length, 1);
      expect(items.first.isLost, isTrue);
    });
  });
}
