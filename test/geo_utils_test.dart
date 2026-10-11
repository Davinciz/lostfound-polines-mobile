import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/utils/geo_utils.dart';
import 'package:campus_lostfound_mobile/models/building.dart';

void main() {
  group('haversineDistance', () {
    test('known distance calculation', () {
      final d = haversineDistance(-7.0527, 110.4345, -7.0530, 110.4350);
      expect(d, greaterThan(40));
      expect(d, lessThan(70));
    });

    test('same point returns zero', () {
      final d = haversineDistance(-7.0527, 110.4345, -7.0527, 110.4345);
      expect(d, closeTo(0, 0.1));
    });
  });

  group('getNearestBuildings', () {
    final buildings = [
      Building(
        id: '1',
        name: 'Gedung A',
        code: 'A',
        type: 'academic',
        latitude: -7.0527,
        longitude: 110.4345,
      ),
      Building(
        id: '2',
        name: 'Gedung B',
        code: 'B',
        type: 'academic',
        latitude: -7.0530,
        longitude: 110.4350,
      ),
      Building(
        id: '3',
        name: 'Gedung C',
        code: 'C',
        type: 'academic',
        latitude: -7.0520,
        longitude: 110.4340,
      ),
      Building(
        id: '4',
        name: 'Gedung D',
        code: 'D',
        type: 'academic',
        latitude: -7.0600,
        longitude: 110.4400,
      ),
    ];

    test('max 3 suggestions', () {
      final suggestions = getNearestBuildings(-7.0527, 110.4345, buildings);
      expect(suggestions.length, lessThanOrEqualTo(3));
    });

    test('only within 75m radius', () {
      final suggestions = getNearestBuildings(-7.0527, 110.4345, buildings);
      for (final s in suggestions) {
        expect(s.distance, lessThanOrEqualTo(75));
      }
    });

    test('sorted by distance ascending', () {
      final suggestions = getNearestBuildings(-7.0527, 110.4345, buildings);
      for (int i = 0; i < suggestions.length - 1; i++) {
        expect(suggestions[i].distance, lessThanOrEqualTo(suggestions[i + 1].distance));
      }
    });

    test('empty when all far', () {
      final farBuildings = [
        Building(
          id: '5',
          name: 'Gedung E',
          code: 'E',
          type: 'academic',
          latitude: -7.0700,
          longitude: 110.4500,
        ),
      ];
      final suggestions = getNearestBuildings(-7.0527, 110.4345, farBuildings);
      expect(suggestions, isEmpty);
    });
  });

  group('buildLocationName', () {
    test('building + detail', () {
      final name = buildLocationName('Gedung A', 'Lantai 2');
      expect(name, 'Gedung A, Lantai 2');
    });

    test('building only', () {
      final name = buildLocationName('Gedung A', null);
      expect(name, 'Gedung A');
    });

    test('detail only', () {
      final name = buildLocationName(null, 'Lantai 2');
      expect(name, 'Lantai 2');
    });

    test('no building no detail', () {
      final name = buildLocationName(null, null);
      expect(name, 'Titik di peta (area luar gedung)');
    });

    test('empty strings treated as null', () {
      final name = buildLocationName('', '');
      expect(name, 'Titik di peta (area luar gedung)');
    });
  });
}
