import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/app_logo.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';
import '../profil/notification_screen.dart';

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
  final String? code;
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
    this.code,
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
    code: r.code,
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
    code: r.code,
    foundReport: r,
  );
}

class HomeScreen extends StatefulWidget {
  /// Dipanggil saat search bar beranda ditap → pindah ke tab Cari.
  final VoidCallback? onOpenSearch;

  const HomeScreen({super.key, this.onOpenSearch});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiClient _apiClient = context.read<ApiClient>();

  /// Nilai chip terpilih: 'all', 'lost', 'found', atau key kategori.
  String _filter = 'all';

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
    await Future.wait([_loadLost(), _loadFound()]);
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
      ..._lostReports
          .where((r) => r.status.toJson() == 'pending')
          .map(_HomeItem.fromLost),
      ..._foundReports
          .where((r) => r.status.toJson() == 'pending')
          .map(_HomeItem.fromFound),
    ];
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    switch (_filter) {
      case 'lost':
        return all.where((i) => i.isLost).toList();
      case 'found':
        return all.where((i) => !i.isLost).toList();
      case 'all':
        return all;
      default: // key kategori
        return all.where((i) => i.category == _filter).toList();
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
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AppLogo(),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Notifikasi',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.surface,
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const NotificationScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.notifications_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Reveal(
                      child: Text(
                        'Kehilangan sesuatu\nhari ini?',
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(height: 1.25, letterSpacing: -0.5),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: widget.onOpenSearch,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Cari barang...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(child: _buildFilterChips()),
            if (_lostError != null || _foundError != null)
              SliverToBoxAdapter(child: _buildErrorBanner(context)),
            _buildBody(),
          ],
        ),
      ),
    ),
  );

  Widget _buildFilterChips() {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          _FeedTab(
            label: 'Terbaru',
            selected: _filter == 'all',
            onTap: () => setState(() => _filter = 'all'),
          ),
          const SizedBox(width: 8),
          _FeedTab(
            label: 'Hilang',
            selected: _filter == 'lost',
            onTap: () => setState(() => _filter = 'lost'),
          ),
          const SizedBox(width: 8),
          _FeedTab(
            label: 'Ditemukan',
            selected: _filter == 'found',
            onTap: () => setState(() => _filter = 'found'),
          ),
          for (final key in AppColors.categoryLabels.keys) ...[
            const SizedBox(width: 8),
            CategoryChip(
              category: key,
              selected: _filter == key,
              onTap: () => setState(() => _filter = key),
            ),
          ],
          const SizedBox(width: 8),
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
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${messages.join(' • ')} (menampilkan data yang berhasil dimuat)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: _refresh, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final items = _items;
    if (items.isEmpty) {
      final Widget state;
      if (_isAnyLoading) {
        state = const Center(child: CircularProgressIndicator());
      } else if (_lostError != null && _foundError != null) {
        state = _buildFullErrorState();
      } else {
        state = EmptyState(
          icon: Icons.inbox_outlined,
          title: 'Belum ada laporan',
          message: 'Lapor barang hilang atau ditemukan untuk memulai',
          action: ElevatedButton(
            onPressed: () => openReportForm(context),
            child: const Text('Buat Laporan'),
          ),
        );
      }
      return SliverFillRemaining(hasScrollBody: false, child: state);
    }
    Widget card(_HomeItem item, {bool featured = false}) => FeedReportCard(
      title: item.title,
      isLost: item.isLost,
      createdAt: item.createdAt,
      location: item.locationName,
      featured: featured,
      photoUrl: item.photoUrls.isEmpty ? null : item.photoUrls.first,
      onTap: () => _openDetail(context, item),
    );
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, row) {
          if (row == 0) {
            return Reveal(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: card(items.first, featured: true),
              ),
            );
          }
          final index = 1 + (row - 1) * 2;
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: card(items[index])),
                const SizedBox(width: 14),
                Expanded(
                  child: index + 1 < items.length
                      ? card(items[index + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }, childCount: 1 + ((items.length - 1) / 2).ceil()),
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
            const Icon(Icons.error_outline, size: 64, color: AppColors.danger),
            const SizedBox(height: 16),
            Text(
              'Gagal memuat laporan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Periksa koneksi Anda dan coba lagi.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _refresh, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }
}

class _FeedTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FeedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              color: selected ? AppColors.text : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            height: 3,
            width: selected ? 54 : 0,
            decoration: BoxDecoration(
              color: AppColors.accentYellow,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    ),
  );
}
