import 'lost_report.dart';
import 'found_report.dart';
import 'user.dart';

enum ClaimStatus {
  pending,
  accepted,
  returned,
  rejected,
  withdrawn;

  String toJson() {
    switch (this) {
      case ClaimStatus.pending:
        return 'pending';
      case ClaimStatus.accepted:
        return 'accepted';
      case ClaimStatus.returned:
        return 'returned';
      case ClaimStatus.rejected:
        return 'rejected';
      case ClaimStatus.withdrawn:
        return 'withdrawn';
    }
  }

  factory ClaimStatus.fromJson(String json) {
    switch (json) {
      case 'pending':
        return ClaimStatus.pending;
      case 'accepted':
        return ClaimStatus.accepted;
      case 'returned':
        return ClaimStatus.returned;
      case 'rejected':
        return ClaimStatus.rejected;
      case 'withdrawn':
        return ClaimStatus.withdrawn;
      default:
        return ClaimStatus.pending;
    }
  }
}

class Claim {
  final String id;
  final String lostReportId;
  final String foundReportId;
  final String claimantId;
  final ClaimStatus status;
  final String reason;
  final String? adminNote;
  final String? proofOfTransferPhotoUrl;
  final DateTime? transferredAt;
  final User? transferredBy;
  final LostReport? lostReport;
  final FoundReport? foundReport;
  final User? claimant;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Claim({
    this.id = '',
    required this.lostReportId,
    required this.foundReportId,
    this.claimantId = '',
    required this.status,
    required this.reason,
    this.adminNote,
    this.proofOfTransferPhotoUrl,
    this.transferredAt,
    this.transferredBy,
    this.lostReport,
    this.foundReport,
    this.claimant,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  factory Claim.fromJson(Map<String, dynamic> json) {
    return Claim(
      id: json['id'] as String? ?? '',
      lostReportId: json['lost_report_id'] as String? ?? '',
      foundReportId: json['found_report_id'] as String? ?? '',
      claimantId: json['claimant_id'] as String? ?? '',
      status: json['status'] != null
          ? ClaimStatus.fromJson(json['status'] as String)
          : ClaimStatus.pending,
      reason: json['reason'] as String? ?? '',
      adminNote: json['admin_note'] as String?,
      proofOfTransferPhotoUrl: json['proof_of_transfer_photo_url'] as String?,
      transferredAt: json['transferred_at'] != null
          ? DateTime.parse(json['transferred_at'] as String)
          : null,
      transferredBy: json['transferred_by'] is Map
          ? User.fromJson(json['transferred_by'] as Map<String, dynamic>)
          : null,
      lostReport: json['lost_report'] != null
          ? LostReport.fromJson(json['lost_report'] as Map<String, dynamic>)
          : null,
      foundReport: json['found_report'] != null
          ? FoundReport.fromJson(json['found_report'] as Map<String, dynamic>)
          : null,
      claimant: json['claimant'] != null
          ? User.fromJson(json['claimant'] as Map<String, dynamic>)
          : null,
      createdAt:
          json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      updatedAt:
          json['updated_at'] != null ? DateTime.parse(json['updated_at'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'lost_report_id': lostReportId,
      'found_report_id': foundReportId,
      'claimant_id': claimantId,
      'reason': reason,
      'status': status.toJson(),
    };
  }
}
