import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';

void main() {
  group('User.fromJson parsing', () {
    test('nim null, role user', () {
      final json = {
        'id': 'u-1',
        'name': 'Budi',
        'email': 'demo1@example.test',
        'role': 'user',
      };

      final user = User.fromJson(json);

      expect(user.nim, isNull);
      expect(user.role, equals('user'));
      expect(user.isUser, isTrue);
      expect(user.isAdmin, isFalse);
    });

    test('nim ada, role admin', () {
      final json = {
        'id': 'u-2',
        'name': 'Admin',
        'email': 'demo2@example.test',
        'role': 'admin',
        'nim': '0000000000',
      };

      final user = User.fromJson(json);

      expect(user.nim, equals('0000000000'));
      expect(user.role, equals('admin'));
      expect(user.isAdmin, isTrue);
      expect(user.isUser, isFalse);
    });
  });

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

    test('code dari API di-parse ke field code', () {
      final json = Map<String, dynamic>.from(base)
        ..['code'] = 'LST-261015-0001';

      final report = LostReport.fromJson(json);

      expect(report.code, equals('LST-261015-0001'));
    });

    test('code null menghasilkan null', () {
      final report = LostReport.fromJson(Map<String, dynamic>.from(base));

      expect(report.code, isNull);
    });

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

    test('code dari API di-parse ke field code', () {
      final json = Map<String, dynamic>.from(base)
        ..['code'] = 'FND-261015-0001';

      final report = FoundReport.fromJson(json);

      expect(report.code, equals('FND-261015-0001'));
    });

    test('code null menghasilkan null', () {
      final report = FoundReport.fromJson(Map<String, dynamic>.from(base));

      expect(report.code, isNull);
    });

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

  group('LostReport.toJson building_id serialization', () {
    test('dengan building_id, payload menyertakan building_id', () {
      final report = LostReport(
        reporterId: 'user-1',
        title: 'Jaket hilang',
        description: 'Hilang di Gedung A',
        category: 'jaket_kemeja',
        lostDate: DateTime(2024, 1, 2, 10, 0),
        latitude: -7.05,
        longitude: 110.43,
        locationName: 'Gedung A, Lantai 2',
        buildingId: 'bldg-uuid-123',
        photoUrls: ['http://example.com/photo.jpg'],
        status: ReportStatus.pending,
        createdAt: DateTime(2024, 1, 2, 10, 0),
        updatedAt: DateTime(2024, 1, 2, 10, 0),
      );

      final json = report.toJson();

      expect(json['building_id'], equals('bldg-uuid-123'));
      expect(json.containsKey('building_id'), isTrue);
    });

    test('tanpa building_id, payload tidak menyertakan building_id', () {
      final report = LostReport(
        reporterId: 'user-1',
        title: 'Jaket hilang',
        description: 'Hilang di lapangan',
        category: 'jaket_kemeja',
        lostDate: DateTime(2024, 1, 2, 10, 0),
        latitude: -7.05,
        longitude: 110.43,
        locationName: 'Lapangan parkir',
        photoUrls: ['http://example.com/photo.jpg'],
        status: ReportStatus.pending,
        createdAt: DateTime(2024, 1, 2, 10, 0),
        updatedAt: DateTime(2024, 1, 2, 10, 0),
      );

      final json = report.toJson();

      expect(json.containsKey('building_id'), isFalse);
    });
  });

  group('FoundReport.toJson building_id serialization', () {
    test('dengan building_id, payload menyertakan building_id', () {
      final report = FoundReport(
        reporterId: 'user-1',
        title: 'Dompet ditemukan',
        description: 'Ditemukan di Gedung B',
        category: 'dompet',
        foundDate: DateTime(2024, 1, 2, 10, 0),
        latitude: -7.05,
        longitude: 110.43,
        locationName: 'Gedung B, Ruang 201',
        buildingId: 'bldg-uuid-456',
        photoUrls: ['http://example.com/photo.jpg'],
        status: FoundStatus.pending,
        createdAt: DateTime(2024, 1, 2, 10, 0),
        updatedAt: DateTime(2024, 1, 2, 10, 0),
      );

      final json = report.toJson();

      expect(json['building_id'], equals('bldg-uuid-456'));
      expect(json.containsKey('building_id'), isTrue);
    });

    test('tanpa building_id, payload tidak menyertakan building_id', () {
      final report = FoundReport(
        reporterId: 'user-1',
        title: 'Dompet ditemukan',
        description: 'Ditemukan di koridor',
        category: 'dompet',
        foundDate: DateTime(2024, 1, 2, 10, 0),
        latitude: -7.05,
        longitude: 110.43,
        locationName: 'Koridor utara',
        photoUrls: ['http://example.com/photo.jpg'],
        status: FoundStatus.pending,
        createdAt: DateTime(2024, 1, 2, 10, 0),
        updatedAt: DateTime(2024, 1, 2, 10, 0),
      );

      final json = report.toJson();

      expect(json.containsKey('building_id'), isFalse);
    });
  });
}

