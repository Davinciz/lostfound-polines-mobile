import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/report_filters.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/network_error_state.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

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

  String get photoHeroTag => isLost
      ? 'report-photo-lost-${lostReport!.id}'
      : 'report-photo-found-${foundReport!.id}';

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
  late final ApiClient _apiClient = context.read<ApiClient>();

  List<_MyReport> _all = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  Object? _error;
  int _page = 1;
  int _lastPage = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
      _loadMore();
    }
    return false;
  }

  /// [showFullSpinner] false saat pull-to-refresh: daftar lama tetap tampil.
  Future<void> _load({bool showFullSpinner = true}) async {
    if (showFullSpinner) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final lost = await _apiClient.getLostReports(mine: true);
      final found = await _apiClient.getFoundReports(mine: true);
      final items = _merged(lost.data, found.data);
      if (!mounted) return;
      setState(() {
        _all = items;
        _page = 1;
        _lastPage = math.max(lost.lastPage, found.lastPage);
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_all.isEmpty) _error = e;
      });
      if (_all.isNotEmpty) {
        AppSnackBar.error(context, 'Gagal memuat ulang laporan');
      }
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading || _isLoadingMore || _page >= _lastPage) return;
    setState(() => _isLoadingMore = true);

    try {
      final next = _page + 1;
      final lost = await _apiClient.getLostReports(mine: true, page: next);
      final found = await _apiClient.getFoundReports(mine: true, page: next);
      if (!mounted) return;
      setState(() {
        _all = _merged(lost.data, found.data, base: _all);
        _page = next;
        _lastPage = math.max(lost.lastPage, found.lastPage);
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  /// Gabung + urut terbaru. Halaman lanjutan bisa berisi item lebih tua dari
  /// yang sudah tampil, jadi seluruh daftar diurut ulang tiap load.
  List<_MyReport> _merged(
    List<LostReport> lost,
    List<FoundReport> found, {
    List<_MyReport> base = const [],
  }) {
    return <_MyReport>[
      ...base,
      ...lost.map(_MyReport.fromLost),
      ...found.map(_MyReport.fromFound),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<_MyReport> _forTab(ReportsTab tab) =>
      _all.where((r) => tab.includes(r.status)).toList();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return DefaultTabController(
      length: 3,
      animationDuration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.bg,
          foregroundColor: colors.text,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            'Laporan Saya',
            style: textTheme.titleLarge?.copyWith(
              color: colors.text,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          bottom: TabBar(
            labelColor: colors.primary,
            unselectedLabelColor: colors.textSecondary,
            indicatorColor: colors.primary,
            dividerColor: colors.border,
            labelStyle: textTheme.labelLarge,
            unselectedLabelStyle: textTheme.labelMedium,
            tabs: const [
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
    final colors = AppColors.of(context);
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: colors.primary));
    }

    if (_error != null) {
      if (isNetworkError(_error!)) {
        return NetworkErrorState(onRetry: _load);
      }
      final textTheme = Theme.of(context).textTheme;
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: AppTheme.surfaceDecoration(
                    context,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 56, color: colors.danger),
                      const SizedBox(height: 16),
                      Text(
                        'Server bermasalah',
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        apiErrorMessage(_error!),
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: _primaryButtonStyle(context),
                        onPressed: _load,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return TabBarView(
      children: [for (final tab in ReportsTab.values) _buildTab(tab)],
    );
  }

  Widget _buildTab(ReportsTab tab) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final items = _forTab(tab);

    if (items.isEmpty) {
      // RefreshIndicator butuh scrollable agar pull-to-refresh tetap aktif
      // di empty state.
      return RefreshIndicator(
        color: colors.primary,
        backgroundColor: colors.surface,
        onRefresh: () => _load(showFullSpinner: false),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.inbox_outlined,
                title: 'Belum ada laporan',
                message: tab == ReportsTab.semua
                    ? null
                    : 'Belum ada laporan di tab ini.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: colors.primary,
      backgroundColor: colors.surface,
      onRefresh: () => _load(showFullSpinner: false),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: items.length + (_isLoadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == items.length) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: colors.primary),
                ),
              );
            }
            final r = items[index];
            return Reveal(
              key: ValueKey(r.photoHeroTag),
              delay: disableAnimations
                  ? Duration.zero
                  : Duration(milliseconds: index.clamp(0, 5) * 45),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ReportCard(
                  title: r.title,
                  isLost: r.isLost,
                  status: r.status,
                  locationName: r.locationName,
                  createdAt: r.createdAt,
                  photoUrl: r.photoUrls.isNotEmpty ? r.photoUrls.first : null,
                  code: r.code,
                  heroTag: r.photoHeroTag,
                  onTap: () => _openDetail(r),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  ButtonStyle _primaryButtonStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return ElevatedButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  void _openDetail(_MyReport r) {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(arguments: r.photoHeroTag),
        builder: (_) => r.isLost
            ? LostReportDetailScreen(report: r.lostReport!)
            : FoundReportDetailScreen(report: r.foundReport!),
      ),
    );
  }
}
