import 'package:flutter/material.dart';
import 'report_form_screen.dart';

/// Entry point lama untuk form laporan hilang.
/// Isi form ada di [ReportFormScreen] (toggle Hilang/Ditemukan, Design.md §5.8).
class LostReportFormScreen extends StatelessWidget {
  const LostReportFormScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const ReportFormScreen(initialIsLost: true);
}
