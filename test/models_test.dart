import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';

void main() {
  group('LostReport.fromJson numeric parsing', () {
    final base = <String, dynamic>{
      'id': 'lr-1',
      'reporter_id': 'user-1',
      'title': 'Dompet hilang',
      'description': 'Hilang di kantin',
      'category': 'dompet',
      'lost_date': '2024-01-02T03:04:05Z',
      'location_name': 'Kantin',
      'photo_urls': <String>['http://example.com/a.jpg'],
      'status': 'pending',
      'created_at': '2024-01-02T03:04:05Z',
      'updated_at': '2024-01-02T03:04:05Z',
    };

    test('latitude/longitude sebagai String menghasilkan double', () {
      final json = Map<String, dynamic>.from(base)
        ..['latitude'] = '-7.05407820'
        ..['longitude'] = '110.43441780';

      final report = LostReport.fromJson(json);

      expect(report.latitude, equals(-7.05407820));
      expect(report.longitude, equals(110.43441780));
      expect(report.latitude, isA<double>());
      expect(report.longitude, isA<double>());
    });

    test('latitude/longitude sebagai num menghasilkan double', () {
      final json = Map<String, dynamic>.from(base)
        ..['latitude'] = -7.05407820
        ..['longitude'] = 110.43441780;

      final report = LostReport.fromJson(json);

      expect(report.latitude, equals(-7.05407820));
      expect(report.longitude, equals(110.43441780));
      expect(report.latitude, isA<double>());
      expect(report.longitude, isA<double>());
    });

    test('latitude/longitude null/default menghasilkan 0.0', () {
      final report = LostReport.fromJson(Map<String, dynamic>.from(base));
      expect(report.latitude, equals(0.0));
      expect(report.longitude, equals(0.0));
    });
  });

  group('FoundReport.fromJson numeric parsing', () {
    final base = <String, dynamic>{
      'id': 'fr-1',
      'reporter_id': 'user-1',
      'title': 'Dompet ditemukan',
      'description': 'Ditemukan di kantin',
      'category': 'dompet',
      'found_date': '2024-01-02T03:04:05Z',
      'location_name': 'Kantin',
      'photo_urls': <String>['http://example.com/a.jpg'],
      'status': 'pending',
      'created_at': '2024-01-02T03:04:05Z',
      'updated_at': '2024-01-02T03:04:05Z',
    };

    test('latitude/longitude sebagai String menghasilkan double', () {
      final json = Map<String, dynamic>.from(base)
        ..['latitude'] = '-7.05407820'
        ..['longitude'] = '110.43441780';

      final report = FoundReport.fromJson(json);

      expect(report.latitude, equals(-7.05407820));
      expect(report.longitude, equals(110.43441780));
      expect(report.latitude, isA<double>());
      expect(report.longitude, isA<double>());
    });

    test('latitude/longitude sebagai num menghasilkan double', () {
      final json = Map<String, dynamic>.from(base)
        ..['latitude'] = -7.05407820
        ..['longitude'] = 110.43441780;

      final report = FoundReport.fromJson(json);

      expect(report.latitude, equals(-7.05407820));
      expect(report.longitude, equals(110.43441780));
      expect(report.latitude, isA<double>());
      expect(report.longitude, isA<double>());
    });

    test('latitude/longitude null/default menghasilkan 0.0', () {
      final report = FoundReport.fromJson(Map<String, dynamic>.from(base));
      expect(report.latitude, equals(0.0));
      expect(report.longitude, equals(0.0));
    });
  });
}
