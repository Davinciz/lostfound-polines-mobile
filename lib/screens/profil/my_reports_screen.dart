import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

/// Tab Laporan Saya (Design.md §5.11).
enum _ReportsTab { semua, aktif, selesai }

/// Item gabungan laporan milik sendiri.
class _MyReport {
  final bool isLost;
  final String title;
  final String? code;
  final String category;
  final String? locationName;
  final List<String> photoUrls;
  final DateTime createdAt;
  final String status; // lowercase
  final LostReport? lostReport;
  final FoundReport? foundReport;

  const _MyReport({
    required this.isLost,
    required this.title,
    required this.code,
    required this.category,
    required this.locationName,
    required this.photoUrls,
    required this.createdAt,
    required this.status,
    this.lostReport,
    this.foundReport,
  });

  factory _MyReport.fromLost(LostReport r) => _MyReport(
        isLost: true,
        title: r.title,
        code: r.code,
        category: r.category,
        locationName: r.locationName,
        photoUrls: r.photoUrls,
        createdAt: r.createdAt,
        status: r.status.toJson(),
        lostReport: r,
      );

  factory _MyReport.fromFound(FoundReport r) => _MyReport(
        isLost: false,
        title: r.title,
        code: r.code,
        category: r.category,
        locationName: r.locationName,
        photoUrls: r.photoUrls,
        createdAt: r.createdAt,
        status: r.status.toJson(),
        foundReport: r,
      );
}

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  final ApiClient _apiClient = ApiClient();

  List<_MyReport> _all = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // ponytail: satu halaman besar + merge; pagination per-sumber dilepas
      // karena tab kini gabungan (Semua/Aktif/Selesai). Tambah paging bila
      // laporan milik user melebihi 50.
      final lost = await _apiClient.getLostReports(mine: true, perPage: 50);
      final found = await _apiClient.getFoundReports(mine: true, perPage: 50);
      final items = <_MyReport>[
        ...lost.data.map(_MyReport.fromLost),
        ...found.data.map(_MyReport.fromFound),
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (mounted) {
        setState(() {
          _all = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  List<_MyReport> _forTab(_ReportsTab tab) {
    switch (tab) {
      case _ReportsTab.semua:
        return _all;
      case _ReportsTab.aktif:
        return _all
            .where((r) => r.status == 'pending' || r.status == 'claimed')
            .toList();
      case _ReportsTab.selesai:
        return _all
            .where((r) => r.status == 'returned' || r.status == 'closed')
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Laporan Saya'),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Semua'),
              Tab(text: 'Aktif'),
              Tab(text: 'Selesai'),
            ],
          ),
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: AppColors.danger),
              const SizedBox(height: 16),
              Text('Terjadi kesalahan',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(_error!,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    return TabBarView(
      children: [
        for (final tab in _ReportsTab.values) _buildTab(tab),
      ],
    );
  }

  Widget _buildTab(_ReportsTab tab) {
    final items = _forTab(tab);

    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.inbox_outlined,
        title: 'Belum ada laporan',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final r = items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ReportCard(
              title: r.title,
              isLost: r.isLost,
              status: r.status,
              locationName: r.locationName,
              createdAt: r.createdAt,
              photoUrl: r.photoUrls.isNotEmpty ? r.photoUrls.first : null,
              code: r.code,
              onTap: () => _openDetail(r),
            ),
          );
        },
      ),
    );
  }

  void _openDetail(_MyReport r) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => r.isLost
            ? LostReportDetailScreen(report: r.lostReport!)
            : FoundReportDetailScreen(report: r.foundReport!),
      ),
    );
  }
}