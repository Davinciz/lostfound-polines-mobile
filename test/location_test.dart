import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/services/location_service.dart';

String formatLocationName({String? buildingName, String? detail}) {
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
  TestWidgetsFlutterBinding.ensureInitialized();

  const locationChannel = MethodChannel('lyokone/location');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(locationChannel, null);
  });

  group('LocationService', () {
    test('accepts limited location permission', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(locationChannel, (call) async {
            switch (call.method) {
              case 'serviceEnabled':
                return 1;
              case 'hasPermission':
                return 3;
              case 'getLocation':
                return <String, dynamic>{
                  'latitude': -7.05,
                  'longitude': 110.43,
                };
              default:
                throw PlatformException(
                  code: 'unexpected',
                  message: call.method,
                );
            }
          });

      final location = await LocationService().getCurrentLocation();

      expect(location?.latitude, -7.05);
      expect(location?.longitude, 110.43);
    });

    test('times out when plugin location lookup does not complete', () async {
      final pendingLocation = Completer<dynamic>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(locationChannel, (call) async {
            switch (call.method) {
              case 'serviceEnabled':
                return 1;
              case 'hasPermission':
                return 3;
              case 'getLocation':
                return pendingLocation.future;
              default:
                throw PlatformException(
                  code: 'unexpected',
                  message: call.method,
                );
            }
          });

      await expectLater(
        LocationService(locationTimeout: const Duration(milliseconds: 20))
            .getCurrentLocation(),
        throwsA(isA<TimeoutException>()),
      );
      pendingLocation.complete(null);
    });
  });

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
      expect(formatLocationName(buildingName: '', detail: 'Kantin'), 'Kantin');
    });

    test('no building and no detail returns empty string', () {
      expect(formatLocationName(buildingName: null, detail: null), '');
      expect(formatLocationName(buildingName: '', detail: ''), '');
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
