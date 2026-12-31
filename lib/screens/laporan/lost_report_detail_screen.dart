import 'package:flutter/material.dart';
import '../../models/lost_report.dart';
import 'report_detail_screen.dart';

class LostReportDetailScreen extends StatelessWidget {
  final LostReport report;

  const LostReportDetailScreen({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    return ReportDetailView(
      lostReport: report,
      data: ReportDetailData(
        isLost: true,
        id: report.id,
        title: report.title,
        code: report.code,
        description: report.description,
        category: report.category,
        eventDate: report.lostDate,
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
