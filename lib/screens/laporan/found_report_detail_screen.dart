import 'package:flutter/material.dart';
import '../../models/found_report.dart';
import 'report_detail_screen.dart';

class FoundReportDetailScreen extends StatelessWidget {
  final FoundReport report;

  const FoundReportDetailScreen({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    return ReportDetailView(
      foundReport: report,
      data: ReportDetailData(
        isLost: false,
        id: report.id,
        title: report.title,
        code: report.code,
        description: report.description,
        category: report.category,
        eventDate: report.foundDate,
        createdAt: report.createdAt,
        photoUrls: report.photoUrls,
        status: report.status.toJson(),
        reporterId: report.reporterId,
        reporter: report.reporter,
        latitude: report.latitude,
        longitude: report.longitude,
        locationName: report.locationName,
      ),
    );
  }
}
