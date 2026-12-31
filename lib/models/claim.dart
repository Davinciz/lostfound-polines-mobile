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
  final String? lostReportId;
  final String? foundReportId;
  final String claimantId;
  final ClaimStatus status;
  final String reason;
  final DateTime? acceptedAt;
  final String? closedReason;
  final String? counterpartWhatsapp;
  final String? closedBy;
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
    this.lostReportId,
    this.foundReportId,
    this.claimantId = '',
    required this.status,
    required this.reason,
    this.acceptedAt,
    this.closedReason,
    this.counterpartWhatsapp,
    this.closedBy,
    this.adminNote,
    this.proofOfTransferPhotoUrl,
    this.transferredAt,
    this.transferredBy,
    this.lostReport,
    this.foundReport,
    this.claimant,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  factory Claim.fromJson(Map<String, dynamic> json) {
    return Claim(
      id: json['id'] as String? ?? '',
      lostReportId: json['lost_report_id'] as String?,
      foundReportId: json['found_report_id'] as String?,
      claimantId: json['claimant_id'] as String? ?? '',
      status: json['status'] != null
          ? ClaimStatus.fromJson(json['status'] as String)
          : ClaimStatus.pending,
      reason: json['reason'] as String? ?? '',
      acceptedAt: DateTime.tryParse(json['accepted_at']?.toString() ?? '')?.toLocal(),
      closedReason: json['closed_reason'] is String
          ? json['closed_reason']
          : null,
      counterpartWhatsapp:
          json['counterpart_whatsapp'] is String &&
              RegExp(r'^628\d{8,11}$')
                  .hasMatch(json['counterpart_whatsapp'] as String)
          ? json['counterpart_whatsapp'] as String
          : null,
      closedBy: json['closed_by'] is String ? json['closed_by'] : null,
      adminNote: json['admin_note'] as String?,
      proofOfTransferPhotoUrl: json['proof_of_transfer_photo_url'] as String?,
      transferredAt: json['transferred_at'] != null
          ? DateTime.parse(json['transferred_at'] as String).toLocal()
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
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toLocal()
          : DateTime.now(),
    );
  }

  bool isClaimant(String? userId) =>
      userId != null && userId.isNotEmpty && claimantId == userId;

  bool get targetsFound =>
      foundReport != null &&
      foundReport!.reporterId.isNotEmpty &&
      foundReport!.reporterId != claimantId;

  String? get receiverId {
    if (targetsFound) return foundReport!.reporterId;
    final reporter = lostReport?.reporterId;
    return reporter != null && reporter.isNotEmpty && reporter != claimantId
        ? reporter
        : null;
  }

  bool isReceiver(String? userId) =>
      userId != null && userId.isNotEmpty && receiverId == userId;

  // Admin's existing rejection endpoint writes only admin_note.
  bool get rejectedByAdmin =>
      status == ClaimStatus.rejected &&
      closedReason == null &&
      closedBy == null &&
      adminNote?.trim().isNotEmpty == true;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'reason': reason};
    if (lostReportId != null) map['lost_report_id'] = lostReportId;
    if (foundReportId != null) map['found_report_id'] = foundReportId;
    return map;
  }
}
