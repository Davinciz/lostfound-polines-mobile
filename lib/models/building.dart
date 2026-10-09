import '../utils/json_utils.dart';

class Building {
  final String id;
  final String name;
  final String code;
  final String type;
  final double latitude;
  final double longitude;

  Building({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    required this.latitude,
    required this.longitude,
  });

  factory Building.fromJson(Map<String, dynamic> json) {
    return Building(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
      type: json['type'] as String? ?? '',
      latitude: parseDouble(json['latitude']) ?? 0.0,
      longitude: parseDouble(json['longitude']) ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'type': type,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
