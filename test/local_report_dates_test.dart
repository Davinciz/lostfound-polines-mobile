import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/utils/report_filters.dart';
import 'package:campus_lostfound_mobile/utils/time_ago.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  const text = '2026-12-11T19:30:00Z';
  final utc = DateTime.parse(text);
  final local = utc.toLocal();

  test(
    'UTC claim and report timestamps retain their instant in local time',
    () {
      final claim = Claim.fromJson({
        'accepted_at': text,
        'transferred_at': text,
        'created_at': text,
        'updated_at': text,
      });
      final found = FoundReport.fromJson({
        'found_date': text,
        'created_at': text,
        'updated_at': text,
      });
      final lost = LostReport.fromJson({
        'lost_date': text,
        'created_at': text,
        'updated_at': text,
      });

      for (final date in [
        claim.acceptedAt,
        claim.transferredAt,
        claim.createdAt,
        claim.updatedAt,
        found.foundDate,
        found.createdAt,
        found.updatedAt,
        lost.lostDate,
        lost.createdAt,
        lost.updatedAt,
      ]) {
        expect(date!.isUtc, isFalse);
        expect(date.isAtSameMomentAs(utc), isTrue);
        expect(date.hour, local.hour);
      }
    },
  );

  test('legacy date-only reports and nullable or invalid claim dates keep their contract', () {
    expect(
      LostReport.fromJson({'lost_date': '2026-12-11'}).lostDate,
      DateTime(2026, 12, 11),
    );
    expect(Claim.fromJson({}).transferredAt, isNull);
    expect(Claim.fromJson({'accepted_at': 'invalid'}).acceptedAt, isNull);
    expect(
      () => FoundReport.fromJson({'found_date': 'invalid'}),
      throwsFormatException,
    );
  });

  test('date range and absolute timeAgo use the local calendar day', () async {
    await initializeDateFormatting('id_ID');
    final localDay = DateUtils.dateOnly(local);
    final filter = SearchCriteria(
      dateRange: DateTimeRange(start: localDay, end: localDay),
    );
    expect(filter.matchesDate(utc), isTrue);
    expect(
      filter.matchesDate(localDay.subtract(const Duration(days: 2))),
      isFalse,
    );
    final now = DateTime.utc(2026, 12, 25);
    expect(timeAgo(utc, now: now), '${local.day} Des 2026');
    if (local.timeZoneOffset == const Duration(hours: 7)) {
      expect(localDay, DateTime(2026, 12, 12));
      expect(formatDate(utc, withTime: true), '12 Des 2026, 02:30');
      filter.dateRange = DateTimeRange(
        start: DateTime(2026, 12, 11),
        end: DateTime(2026, 12, 11),
      );
      expect(filter.matchesDate(utc), isFalse);
    }
  });
}
