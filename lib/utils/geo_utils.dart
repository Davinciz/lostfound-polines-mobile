import 'dart:math';
import '../models/building.dart';

double haversineDistance(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000;
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
      sin(dLon / 2) * sin(dLon / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c;
}

double _toRadians(double degrees) => degrees * pi / 180;

List<BuildingSuggestion> getNearestBuildings(
  double pinLat,
  double pinLon,
  List<Building> buildings, {
  double maxDistance = 75.0,
  int maxCount = 3,
}) {
  final suggestions = <BuildingSuggestion>[];
  for (final building in buildings) {
    final distance = haversineDistance(
      pinLat,
      pinLon,
      building.latitude,
      building.longitude,
    );
    if (distance <= maxDistance) {
      suggestions.add(BuildingSuggestion(building: building, distance: distance));
    }
  }
  suggestions.sort((a, b) => a.distance.compareTo(b.distance));
  return suggestions.take(maxCount).toList();
}

String buildLocationName(String? buildingName, String? detail) {
  if (buildingName != null && buildingName.isNotEmpty) {
    if (detail != null && detail.isNotEmpty) {
      return '$buildingName, $detail';
    }
    return buildingName;
  }
  if (detail != null && detail.isNotEmpty) {
    return detail;
  }
  return 'Titik di peta (area luar gedung)';
}

class BuildingSuggestion {
  final Building building;
  final double distance;

  BuildingSuggestion({required this.building, required this.distance});
}
