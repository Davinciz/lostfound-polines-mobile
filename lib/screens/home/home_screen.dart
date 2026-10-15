import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/found_report_form_screen.dart';
import '../laporan/lost_report_detail_screen.dart';
import '../laporan/lost_report_form_screen.dart';

/// Filter beranda.
enum HomeFilter { all, lost, found }

/// Item gabungan untuk beranda. Membungkus salah satu dari LostReport / FoundReport.
class _HomeItem {
  final String id;
  final DateTime createdAt;
  final String title;
  final String description;
  final String category;
  final String? locationName;
  final List<String> photoUrls;
  final dynamic status; // ReportStatus atau FoundStatus
  final bool isLost; // true = Hilang, false = Ditemukan
  final LostReport? lostReport;
  final FoundReport? foundReport;

  const _HomeItem({
    required this.id,
    required this.createdAt,
    required this.title,
    required this.description,
    required this.category,
    required this.locationName,
    required this.photoUrls,
    required this.status,
    required this.isLost,
    this.lostReport,
    this.foundReport,
  });

  factory _HomeItem.fromLost(LostReport r) => _HomeItem(
        id: r.id,
        createdAt: r.createdAt,
        title: r.title,
        description: r.description,
        category: r.category,
        locationName: r.locationName,
        photoUrls: r.photoUrls,
        status: r.status,
        isLost: true,
        lostReport: r,
      );

  factory _HomeItem.fromFound(FoundReport r) => _HomeItem(
        id: r.id,
        createdAt: r.createdAt,
        title: r.title,
        description: r.description,
        category: r.category,
        locationName: r.locationName,
        photoUrls: r.photoUrls,
        status: r.status,
        isLost: false,
        foundReport: r,
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiClient _apiClient = ApiClient();

  HomeFilter _filter = HomeFilter.all;

  // Data mentah per sumber.
  List<LostReport> _lostReports = [];
  List<FoundReport> _foundReports = [];

  // Status per sumber (satu endpoint gagal tidak menyembunyikan yang lain).
  bool _isLoadingLost = true;
  bool _isLoadingFound = true;
  String? _lostError;
  String? _foundError;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    // Muat kedua sumber secara paralel, tetapi tangkap error per-sumber.
    final lostFuture = _loadLost();
    final foundFuture = _loadFound();
    await Future.wait([lostFuture, foundFuture]);
  }

  Future<void> _loadLost() async {
    setState(() {
      _isLoadingLost = true;
      _lostError = null;
    });

    try {
      final response = await _apiClient.getLostReports(status: 'pending');
      if (mounted) {
        setState(() {
          _lostReports = response.data;
          _isLoadingLost = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lostError = 'Gagal memuat laporan hilang';
          _isLoadingLost = false;
        });
      }
    }
  }

  Future<void> _loadFound() async {
    setState(() {
      _isLoadingFound = true;
      _foundError = null;
    });

    try {
      final response = await _apiClient.getFoundReports(status: 'pending');
      if (mounted) {
        setState(() {
          _foundReports = response.data;
          _isLoadingFound = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _foundError = 'Gagal memuat laporan ditemukan';
          _isLoadingFound = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    await _loadAll();
  }

  bool get _isAnyLoading => _isLoadingLost || _isLoadingFound;

  /// Gabungkan kedua sumber, urutkan created_at terbaru, lalu terapkan filter.
  List<_HomeItem> get _items {
    final all = <_HomeItem>[
      ..._lostReports.map(_HomeItem.fromLost),
      ..._foundReports.map(_HomeItem.fromFound),
    ];
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    switch (_filter) {
      case HomeFilter.lost:
        return all.where((i) => i.isLost).toList();
      case HomeFilter.found:
        return all.where((i) => !i.isLost).toList();
      case HomeFilter.all:
        return all;
    }
  }

  void _openDetail(BuildContext context, _HomeItem item) {
    if (item.isLost) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LostReportDetailScreen(report: item.lostReport!),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FoundReportDetailScreen(report: item.foundReport!),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Lost & Found'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              // TODO: Notifications screen
            },
          ),
        ],
      ),
      body: LoadingOverlay(
        isLoading: _isAnyLoading && _items.isEmpty,
        child: Column(
          children: [
            _buildFilterChips(context),
            // Banner error per-sumber (jika ada) tanpa menyembunyikan yang lain.
            if (_lostError != null || _foundError != null)
              _buildErrorBanner(context),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showLaporDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Lapor Barang'),
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    Widget chip({
      required HomeFilter filter,
      required String label,
      required Color color,
    }) {
      final selected = _filter == filter;
      return GestureDetector(
        onTap: () => setState(() => _filter = filter),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : color,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          chip(filter: HomeFilter.all, label: 'Semua', color: AppColors.primary),
          const SizedBox(width: 8),
          chip(filter: HomeFilter.lost, label: 'Hilang', color: AppColors.rejected),
          const SizedBox(width: 8),
          chip(filter: HomeFilter.found, label: 'Ditemukan', color: AppColors.returned),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context) {
    final messages = <String>[];
    if (_lostError != null) messages.add(_lostError!);
    if (_foundError != null) messages.add(_foundError!);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.pending.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.pending.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              size: 18, color: AppColors.pending),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${messages.join(' • ')} (menampilkan data yang berhasil dimuat)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: _refresh,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final items = _items;

    if (items.isEmpty) {
      // Loading penuh dengan kedua sumber masih memuat.
      if (_isAnyLoading) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }

      // Kedua sumber error dan tidak ada data sama sekali.
      if (_lostError != null && _foundError != null) {
        return _buildFullErrorState();
      }

      // Data kosong (tidak ada laporan).
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _ReportCard(
            item: item,
            onTap: () => _openDetail(context, item),
          );
        },
      ),
    );
  }

  Widget _buildFullErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: AppColors.rejected),
            const SizedBox(height: 16),
            Text(
              'Gagal memuat laporan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Periksa koneksi Anda dan coba lagi.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _refresh,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada laporan',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Lapor barang hilang atau ditemukan untuk memulai',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  void _showLaporDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.rejected.withValues(alpha: 0.1),
                  child: const Icon(Icons.looks_one, color: AppColors.rejected),
                ),
                title: const Text('Barang Hilang'),
                subtitle: const Text('Lapor barang yang hilang'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const LostReportFormScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.returned.withValues(alpha: 0.1),
                  child:
                      const Icon(Icons.looks_two, color: AppColors.returned),
                ),
                title: const Text('Barang Ditemukan'),
                subtitle: const Text('Lapor barang yang ditemukan'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FoundReportFormScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  final _HomeItem item;
  final VoidCallback onTap;

  const _ReportCard({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final typeColor = item.isLost ? AppColors.rejected : AppColors.returned;
    final typeLabel = item.isLost ? 'Hilang' : 'Ditemukan';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.photoUrls.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  item.photoUrls.first,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey.shade200,
                      child: const Icon(
                        Icons.image_not_supported,
                        size: 48,
                        color: Colors.grey,
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      StatusBadge(status: item.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Label jenis laporan (Hilang/Ditemukan) dengan warna berbeda.
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: typeColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      typeLabel,
                      style: TextStyle(
                        color: typeColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.category_outlined,
                        size: 16,
                        color: AppColors.categoryColors[item.category],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppColors.categoryLabels[item.category] ?? item.category,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Spacer(),
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.locationName ?? 'Lokasi tidak diketahui',
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
