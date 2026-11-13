import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';

void main() {
  group('Claim.fromJson nullable id parsing', () {
    test('lost_report_id dan found_report_id null tidak error', () {
      final json = {
        'id': 'c-1',
        'claimant_id': 'user-1',
        'reason': 'Ini barang saya',
        'status': 'pending',
        'created_at': '2024-01-02T03:04:05Z',
        'updated_at': '2024-01-02T03:04:05Z',
      };

      final claim = Claim.fromJson(json);

      expect(claim.id, 'c-1');
      expect(claim.lostReportId, isNull);
      expect(claim.foundReportId, isNull);
      expect(claim.reason, 'Ini barang saya');
    });

    test('hanya lost_report_id terisi', () {
      final json = {
        'id': 'c-2',
        'lost_report_id': 'lr-1',
        'claimant_id': 'user-1',
        'reason': 'Saya menemukan barang ini',
        'status': 'pending',
        'created_at': '2024-01-02T03:04:05Z',
        'updated_at': '2024-01-02T03:04:05Z',
      };

      final claim = Claim.fromJson(json);

      expect(claim.lostReportId, 'lr-1');
      expect(claim.foundReportId, isNull);
    });
  });

  group('Claim.toJson tidak mengirim field null/tidak relevan', () {
    test('hanya found_report_id + reason', () {
      final claim = Claim(
        foundReportId: 'fr-1',
        reason: 'Ini barang saya',
        status: ClaimStatus.pending,
      );

      final json = claim.toJson();

      expect(json.containsKey('found_report_id'), isTrue);
      expect(json['found_report_id'], 'fr-1');
      expect(json.containsKey('lost_report_id'), isFalse);
      expect(json.containsKey('claimant_id'), isFalse);
      expect(json.containsKey('status'), isFalse);
      expect(json['reason'], 'Ini barang saya');
    });

    test('dua id + reason', () {
      final claim = Claim(
        lostReportId: 'lr-1',
        foundReportId: 'fr-1',
        reason: 'Cocok dengan laporan saya',
        status: ClaimStatus.pending,
      );

      final json = claim.toJson();

      expect(json['lost_report_id'], 'lr-1');
      expect(json['found_report_id'], 'fr-1');
      expect(json['reason'], 'Cocok dengan laporan saya');
      expect(json.length, 3);
    });
  });

  group('Claim counterpart WhatsApp parsing', () {
    test('accepts only a valid normalized Indonesian number', () {
      Claim parse(Map<String, dynamic> extra) => Claim.fromJson({
        'id': 'c-wa',
        'status': 'accepted',
        'reason': 'reason',
        ...extra,
      });

      expect(
        parse({'counterpart_whatsapp': '6281000000001'}).counterpartWhatsapp,
        '6281000000001',
      );
      expect(parse({'counterpart_whatsapp': null}).counterpartWhatsapp, isNull);
      expect(parse({}).counterpartWhatsapp, isNull);
      expect(parse({'counterpart_whatsapp': ''}).counterpartWhatsapp, isNull);
      for (final value in ['081000000001', '+6281000000001', '628123', 'abc']) {
        expect(
          parse({'counterpart_whatsapp': value}).counterpartWhatsapp,
          isNull,
          reason: '$value must not be exposed as a usable number',
        );
      }
      expect(
        parse({'counterpart_whatsapp': 6281000000001}).counterpartWhatsapp,
        isNull,
      );
    });
  });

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
