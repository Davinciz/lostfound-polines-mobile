import '../utils/json_utils.dart';
import 'user.dart';

enum FoundStatus {
  pending,
  claimed,
  returned,
  closed;

  String toJson() {
    switch (this) {
      case FoundStatus.pending:
        return 'pending';
      case FoundStatus.claimed:
        return 'claimed';
      case FoundStatus.returned:
        return 'returned';
      case FoundStatus.closed:
        return 'closed';
    }
  }

  factory FoundStatus.fromJson(String json) {
    switch (json) {
      case 'pending':
        return FoundStatus.pending;
      case 'claimed':
        return FoundStatus.claimed;
      case 'returned':
        return FoundStatus.returned;
      case 'closed':
        return FoundStatus.closed;
      default:
        return FoundStatus.pending;
    }
  }
}

class FoundReport {
  final String id;
  final String? code;
  final String reporterId;
  final String title;
  final String description;
  final String category;
  final DateTime foundDate;
  final double latitude;
  final double longitude;
  final String? locationName;
  final String? buildingId;
  final List<String> photoUrls;
  final FoundStatus status;
  final User? reporter;
  final DateTime createdAt;
  final DateTime updatedAt;

  FoundReport({
    this.id = '',
    this.code,
    required this.reporterId,
    required this.title,
    required this.description,
    required this.category,
    required this.foundDate,
    required this.latitude,
    required this.longitude,
    this.locationName,
    this.buildingId,
    required this.photoUrls,
    required this.status,
    this.reporter,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FoundReport.fromJson(Map<String, dynamic> json) {
    return FoundReport(
      id: json['id'] as String? ?? '',
      code: json['code'] as String?,
      reporterId: json['reporter_id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? 'lainnya',
      foundDate: json['found_date'] != null
          ? DateTime.parse(json['found_date'] as String).toLocal()
          : DateTime.now(),
      latitude: parseDouble(json['latitude']) ?? 0.0,
      longitude: parseDouble(json['longitude']) ?? 0.0,
      locationName: json['location_name'] as String?,
      buildingId: json['building_id'] as String?,
      photoUrls: (json['photo_urls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      status: json['status'] != null
          ? FoundStatus.fromJson(json['status'] as String)
          : FoundStatus.pending,
      reporter: json['reporter'] != null
          ? User.fromJson(json['reporter'] as Map<String, dynamic>)
          : null,
      createdAt:
          json['created_at'] != null ? DateTime.parse(json['created_at'] as String).toLocal() : DateTime.now(),
      updatedAt:
          json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String).toLocal() : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    final json = {
      'id': id,
      'reporter_id': reporterId,
      'title': title,
      'description': description,
      'category': category,
      'found_date': foundDate.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'location_name': locationName,
      'photo_urls': photoUrls,
      'status': status.toJson(),
    };
    if (buildingId != null) {
      json['building_id'] = buildingId;
    }
    return json;
  }
}
