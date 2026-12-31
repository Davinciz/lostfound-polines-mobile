import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:campus_lostfound_mobile/utils/time_ago.dart';

void main() {
  final now = DateTime(2026, 10, 18, 12, 0, 0);

  group('timeAgo (locale id_ID)', () {
    test('kurang dari 1 menit -> Baru saja', () {
      expect(timeAgo(now.subtract(const Duration(seconds: 30)), now: now),
          'Baru saja');
    });

    test('menit', () {
      expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now),
          '5 menit lalu');
    });

    test('jam', () {
      expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now),
          '3 jam lalu');
    });

    test('kemarin', () {
      expect(timeAgo(now.subtract(const Duration(days: 1)), now: now), 'Kemarin');
    });

    test('hari', () {
      expect(timeAgo(now.subtract(const Duration(days: 4)), now: now),
          '4 hari lalu');
    });

    test('>= 7 hari -> tanggal', () {
      final result = timeAgo(now.subtract(const Duration(days: 10)), now: now);
      expect(result.contains('2026'), isTrue);
    });

    test('masa depan -> Baru saja', () {
      expect(timeAgo(now.add(const Duration(minutes: 5)), now: now),
          'Baru saja');
    });
  });

  group('formatDate (dd MMM yyyy, id_ID)', () {
    setUpAll(() async {
      await initializeDateFormatting('id_ID');
    });

    test('tanggal saja', () {
      expect(formatDate(DateTime(2026, 10, 5)), '05 Okt 2026');
    });

    test('dengan jam', () {
      expect(formatDate(DateTime(2026, 10, 5, 8, 7), withTime: true),
          '05 Okt 2026, 08:07');
    });

    test('hari dua digit dan bulan pendek', () {
      expect(formatDate(DateTime(2026, 1, 31)), '31 Jan 2026');
    });

    test('nilai UTC dikonversi ke waktu lokal', () {
      final utc = DateTime.utc(2026, 10, 5, 12);
      expect(formatDate(utc, withTime: true),
          formatDate(utc.toLocal(), withTime: true));
    });
  });

  group('chatDateLabel', () {
    test('hari ini', () {
      expect(chatDateLabel(DateTime(2026, 10, 18, 8), now: now), 'Hari Ini');
    });

    test('kemarin', () {
      expect(chatDateLabel(DateTime(2026, 10, 17, 8), now: now), 'Kemarin');
    });

    test('lebih lama -> tanggal penuh', () {
      final result = chatDateLabel(DateTime(2026, 10, 1), now: now);
      expect(result.contains('2026'), isTrue);
    });
  });
}
