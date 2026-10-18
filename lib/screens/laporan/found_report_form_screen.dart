import 'package:flutter/material.dart';
import 'report_form_screen.dart';

/// Entry point lama untuk form laporan ditemukan.
/// Isi form ada di [ReportFormScreen] (toggle Hilang/Ditemukan, Design.md §5.8).
class FoundReportFormScreen extends StatelessWidget {
  const FoundReportFormScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const ReportFormScreen(initialIsLost: false);
}
