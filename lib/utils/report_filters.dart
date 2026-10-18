import 'package:flutter/material.dart';

/// Filter pencarian gabungan (Design.md §5.7).
///
/// Dipakai SearchScreen dan diuji terpisah di `test/report_filters_test.dart`.
class SearchCriteria {
  String? jenis; // 'hilang' / 'ditemukan' / null = semua
  Set<String> categories;
  String? status;
  String? buildingId;
  DateTimeRange? dateRange;

  SearchCriteria({
    this.jenis,
    Set<String>? categories,
    this.status,
    this.buildingId,
    this.dateRange,
  }) : categories = categories ?? {};

  bool get isEmpty =>
      jenis == null &&
      categories.isEmpty &&
      status == null &&
      buildingId == null &&
      dateRange == null;

  bool get isNotEmpty => !isEmpty;

  bool get allowsLost => jenis != 'ditemukan';

  bool get allowsFound => jenis != 'hilang';

  /// Cocok bila semua filter terisi terpenuhi.
  bool matches({
    required String category,
    required String status,
    String? buildingId,
    required DateTime date,
  }) {
    if (categories.isNotEmpty && !categories.contains(category)) return false;
    if (this.status != null && this.status != status) return false;
    if (this.buildingId != null && this.buildingId != buildingId) {
      return false;
    }
    return matchesDate(date);
  }

  /// Bandingkan per hari (jam diabaikan).
  bool matchesDate(DateTime date) {
    final range = dateRange;
    if (range == null) return true;
    final d = DateTime(date.year, date.month, date.day);
    final start = DateTime(range.start.year, range.start.month, range.start.day);
    final end = DateTime(range.end.year, range.end.month, range.end.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }
}

/// Laporan masih berjalan → tab Aktif.
bool isActiveReportStatus(String status) =>
    status == 'pending' || status == 'claimed';

/// Laporan sudah selesai → tab Selesai.
bool isFinishedReportStatus(String status) =>
    status == 'returned' || status == 'closed';

/// Tab Laporan Saya (Design.md §5.11).
enum ReportsTab {
  semua,
  aktif,
  selesai;

  bool includes(String status) {
    switch (this) {
      case ReportsTab.semua:
        return true;
      case ReportsTab.aktif:
        return isActiveReportStatus(status);
      case ReportsTab.selesai:
        return isFinishedReportStatus(status);
    }
  }
}

/// Satu langkah timeline detail barang (Design.md §5.9).
class ReportTimelineStep {
  final String label;
  final bool reached;

  const ReportTimelineStep(this.label, this.reached);
}

/// Timeline diturunkan dari status laporan saja.
///
/// TODO(ui-gap): backend belum menyimpan waktu tiap perubahan status, jadi
/// langkah selain "Dilaporkan" tampil tanpa tanggal.
List<ReportTimelineStep> reportTimeline(String status) {
  const order = ['pending', 'claimed', 'returned'];
  if (status == 'closed') {
    return const [
      ReportTimelineStep('Dilaporkan', true),
      ReportTimelineStep('Ditutup', true),
    ];
  }

  final index = order.indexOf(status);
  final labels = ['Dilaporkan', 'Diklaim', 'Diserahkan'];
  return [
    for (var i = 0; i < labels.length; i++)
      ReportTimelineStep(labels[i], i <= index),
  ];
}
