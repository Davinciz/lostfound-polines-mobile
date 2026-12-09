import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:campus_lostfound_mobile/models/building.dart';
import 'package:campus_lostfound_mobile/screens/laporan/report_form_screen.dart';
import 'package:campus_lostfound_mobile/widgets/location_picker_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('submit without a pin shows location error before photo checks', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ReportFormScreen()));

    await tester.enterText(find.byType(TextFormField).at(0), 'Dompet hitam');
    await tester.enterText(find.byType(TextFormField).at(1), 'Dompet kulit');
    await tester.tap(find.text('Kirim Laporan'));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Tentukan lokasi di peta'),
      ),
      findsOneWidget,
    );
    expect(find.text('Minimal 1 foto wajib dilampirkan'), findsNothing);
  });

  testWidgets('location picker stays mounted while form scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: ReportFormScreen()));

    final locationFinder = find.byType(LocationPickerSection);
    await tester.ensureVisible(locationFinder);
    await tester.pumpAndSettle();
    expect(locationFinder, findsOneWidget);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 700));
    await tester.pumpAndSettle();
    expect(locationFinder, findsOneWidget);
  });

  testWidgets('moving the pin clears the previously selected building', (
    tester,
  ) async {
    double? latestLatitude;
    double? latestLongitude;
    String? latestBuildingId;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationPickerSection(
            reportType: 'lost',
            initialBuildings: [
              Building(
                id: 'building-1',
                name: 'Gedung Uji',
                code: 'GU',
                type: 'academic',
                latitude: -7.0527,
                longitude: 110.4345,
              ),
            ],
            onLocationChanged: (lat, lng, _, buildingId) {
              latestLatitude = lat;
              latestLongitude = lng;
              latestBuildingId = buildingId;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final mapFinder = find.byType(FlutterMap);
    final mapCenter = tester.getCenter(mapFinder);
    await tester.tap(find.byIcon(Icons.apartment));
    await tester.pumpAndSettle();
    expect(latestBuildingId, 'building-1');

    final onMapTap = tester.widget<FlutterMap>(mapFinder).options.onTap!;
    onMapTap(
      TapPosition(mapCenter + const Offset(120, 0), const Offset(120, 150)),
      const LatLng(-7.06, 110.44),
    );
    await tester.pumpAndSettle();

    expect(latestLatitude, isNotNull);
    expect(latestLongitude, isNotNull);
    expect(latestBuildingId, isNull);
  });
}
