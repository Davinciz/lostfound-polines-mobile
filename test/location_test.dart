import 'package:flutter_test/flutter_test.dart';

String formatLocationName({
  String? buildingName,
  String? detail,
}) {
  if (buildingName != null && buildingName.isNotEmpty) {
    if (detail != null && detail.isNotEmpty) {
      return '$buildingName, $detail';
    }
    return buildingName;
  }
  return detail ?? '';
}

bool isValidCoordinates(double? lat, double? lng) {
  if (lat == null || lng == null) return false;
  if (lat == 0 && lng == 0) return false;
  return true;
}

void main() {
  group('Location Name Formatting', () {
    test('building + detail returns "Building, detail"', () {
      expect(
        formatLocationName(buildingName: 'Gedung A', detail: 'Lantai 2'),
        'Gedung A, Lantai 2',
      );
    });

    test('building only returns building name', () {
      expect(
        formatLocationName(buildingName: 'Gedung B', detail: ''),
        'Gedung B',
      );
      expect(
        formatLocationName(buildingName: 'Gedung C', detail: null),
        'Gedung C',
      );
    });

    test('detail only returns detail', () {
      expect(
        formatLocationName(buildingName: null, detail: 'Ruang 201'),
        'Ruang 201',
      );
      expect(
        formatLocationName(buildingName: '', detail: 'Kantin'),
        'Kantin',
      );
    });

    test('no building and no detail returns empty string', () {
      expect(
        formatLocationName(buildingName: null, detail: null),
        '',
      );
      expect(
        formatLocationName(buildingName: '', detail: ''),
        '',
      );
    });
  });

  group('Coordinate Validation', () {
    test('valid coordinates return true', () {
      expect(isValidCoordinates(-7.05, 110.43), true);
      expect(isValidCoordinates(0.0001, 0.0001), true);
      expect(isValidCoordinates(-90, 180), true);
    });

    test('null coordinates return false', () {
      expect(isValidCoordinates(null, null), false);
      expect(isValidCoordinates(-7.05, null), false);
      expect(isValidCoordinates(null, 110.43), false);
    });

    test('0,0 coordinates return false', () {
      expect(isValidCoordinates(0, 0), false);
      expect(isValidCoordinates(0.0, 0.0), false);
    });

    test('only one coordinate is 0 returns true', () {
      expect(isValidCoordinates(0, 110.43), true);
      expect(isValidCoordinates(-7.05, 0), true);
    });
  });
}
