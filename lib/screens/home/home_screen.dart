import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/display_name.dart';
import '../../utils/widgets.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/home_profile_avatar.dart';
import '../../widgets/network_error_state.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';
import '../auth/auth_provider.dart';
import '../profil/profil_screen.dart';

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

  String get photoHeroTag => 'report-photo-${isLost ? 'lost' : 'found'}-$id';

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
  final VoidCallback? onOpenProfile;

  final double bottomNavigationClearance;

  const HomeScreen({
    super.key,
    this.onOpenSearch,
    this.onOpenProfile,
    this.bottomNavigationClearance = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _topPadding = 24.0;
  static const _headerGap = 16.0;
  static const _greetingGap = 8.0;
  static const _sectionGap = 16.0;
  static const _gridGap = 16.0;
  static const _latestLimit = 10;

  late final ApiClient _apiClient = context.read<ApiClient>();

  /// Nilai tab terpilih: 'all', 'lost', atau 'found'.
  String _filter = 'all';

  // Data mentah per sumber.
  List<LostReport> _lostReports = [];
  List<FoundReport> _foundReports = [];

  bool _searchPressed = false;

  // Status per sumber (satu endpoint gagal tidak menyembunyikan yang lain).
  bool _isLoadingLost = true;
  bool _isLoadingFound = true;
  Object? _lostError;
  Object? _foundError;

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
      final response = await _apiClient.getLostReports(
        status: 'pending',
        perPage: _latestLimit,
      );
      if (mounted) {
        setState(() {
          _lostReports = response.data;
          _isLoadingLost = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lostError = e;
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
      final response = await _apiClient.getFoundReports(
        status: 'pending',
        perPage: _latestLimit,
      );
      if (mounted) {
        setState(() {
          _foundReports = response.data;
          _isLoadingFound = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _foundError = e;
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
    all.sort((a, b) {
      final newest = b.createdAt.compareTo(a.createdAt);
      return newest != 0 ? newest : a.photoHeroTag.compareTo(b.photoHeroTag);
    });

    return all
        .where((item) => _filter == 'all' || (_filter == 'lost') == item.isLost)
        .take(_latestLimit)
        .toList();
  }

  void _openDetail(BuildContext context, _HomeItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: RouteSettings(arguments: item.photoHeroTag),
        builder: (_) => item.isLost
            ? LostReportDetailScreen(report: item.lostReport!)
            : FoundReportDetailScreen(report: item.foundReport!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AuthProvider? authProvider;
    try {
      authProvider = context.watch<AuthProvider>();
    } on ProviderNotFoundException {
      authProvider = null;
    }
    final firstName = displayFirstName(authProvider?.user?.name);
    final headlineStyle = Theme.of(context).textTheme.headlineLarge
        ?.copyWith(height: 1.25, letterSpacing: -0.5);
    final items = _items;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, _topPadding, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: AppLogo(width: 144),
                            ),
                          ),
                          HomeProfileAvatar(
                            onTap:
                                widget.onOpenProfile ??
                                () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ProfilScreen(),
                                  ),
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: _headerGap),
                      if (firstName != null) ...[
                        Text(
                          'Halo, $firstName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headlineStyle,
                        ),
                        const SizedBox(height: _greetingGap),
                      ],
                      Reveal(
                        child: Text(
                          'Kehilangan sesuatu\nhari ini?',
                          style: headlineStyle,
                        ),
                      ),
                      const SizedBox(height: _sectionGap),
                      _buildSearchBar(context),
                      const SizedBox(height: _sectionGap),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _buildFilterTabs()),
              if (_lostError != null || _foundError != null)
                SliverToBoxAdapter(
                  child: Reveal(child: _buildErrorBanner(context)),
                ),
              _buildBody(items),
              if (widget.onOpenSearch != null && items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      _sectionGap,
                      24,
                      math.max(38, widget.bottomNavigationClearance),
                    ),
                    child: OutlinedButton(
                      onPressed: widget.onOpenSearch,
                      child: const Text('Lihat semua'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: !disableAnimations && _searchPressed ? 0.985 : 1,
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: AppSurface(
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: widget.onOpenSearch,
          onHighlightChanged: (value) => setState(() {
            _searchPressed = value;
          }),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(
                  Icons.search,
                  size: 20,
                  color: AppColors.of(context).textSecondary,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cari barang...',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTabs() {
    const gap = 4.0;
    const tabs = [
      ('all', 'Terbaru'),
      ('lost', 'Hilang'),
      ('found', 'Ditemukan'),
    ];
    final alignment = switch (_filter) {
      'lost' => Alignment.center,
      'found' => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: AppSurface(
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                Positioned.fill(
                  child: AnimatedAlign(
                    alignment: alignment,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: SizedBox(
                      width:
                          (constraints.maxWidth - gap * (tabs.length - 1)) /
                          tabs.length,
                      height: 36,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.accentYellow,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: Row(
                    spacing: gap,
                    children: [
                      for (final (filter, label) in tabs)
                        Expanded(
                          child: _FeedTab(
                            label: label,
                            selected: _filter == filter,
                            onTap: () => setState(() {
                              _filter = filter;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context) {
    final errors = [_lostError, _foundError].whereType<Object>().toList();
    final networkError = errors.where(isNetworkError).firstOrNull;
    if (networkError != null) {
      return Column(
        children: [
          NetworkErrorState(onRetry: _refresh, compact: true),
          const Text('(menampilkan data yang berhasil dimuat)'),
        ],
      );
    }
    final message = errors
        .map((error) => 'Server bermasalah: ${apiErrorMessage(error)}')
        .join(' • ');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.of(context).warningSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.of(context).warning),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: AppColors.of(context).warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$message (menampilkan data yang berhasil dimuat)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: _refresh, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }

  Widget _buildBody(List<_HomeItem> items) {
    if (items.isEmpty) {
      if (_isAnyLoading) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.bottomNavigationClearance),
            child: const FeedSkeletonGrid(),
          ),
        );
      }
      final Widget state;
      if (_lostError != null && _foundError != null) {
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
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: widget.bottomNavigationClearance),
          child: state,
        ),
      );
    }
    Widget card(_HomeItem item) => FeedReportCard(
      key: ValueKey((item.isLost, item.id)),
      heroTag: item.photoHeroTag,
      title: item.title,
      isLost: item.isLost,
      createdAt: item.createdAt,
      location: item.locationName,
      photoUrl: item.photoUrls.isEmpty ? null : item.photoUrls.first,
      onTap: () => _openDetail(context, item),
    );
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        24,
        _sectionGap,
        24,
        widget.onOpenSearch == null
            ? math.max(38, widget.bottomNavigationClearance)
            : 0,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, row) {
          final index = row * 2;
          final gridRow = Padding(
            padding: EdgeInsets.only(
              bottom: index + 2 < items.length ? _gridGap : 0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: card(items[index])),
                const SizedBox(width: _gridGap),
                Expanded(
                  child: index + 1 < items.length
                      ? card(items[index + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
          return Reveal(
            key: ValueKey('feed-$_filter-$row'),
            delay: Duration(milliseconds: row.clamp(0, 4) * 55),
            child: gridRow,
          );
        }, childCount: (items.length / 2).ceil()),
      ),
    );
  }

  Widget _buildFullErrorState() {
    final networkError = [
      _lostError,
      _foundError,
    ].whereType<Object>().where(isNetworkError).firstOrNull;
    if (networkError != null) {
      return NetworkErrorState(onRetry: _refresh);
    }

    final message = [_lostError, _foundError]
        .whereType<Object>()
        .map((error) => 'Server bermasalah: ${apiErrorMessage(error)}')
        .join(' • ');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: AppColors.of(context).danger,
            ),
            const SizedBox(height: 16),
            Text(
              'Gagal memuat laporan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.of(context).textSecondary),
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
  static final _borderRadius = BorderRadius.circular(999);

  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FeedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: _borderRadius,
      onTap: onTap,
      child: SizedBox(
        height: 36,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected
                    ? AppColors.onAccent
                    : Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFFD4D4D4)
                    : AppColors.of(context).text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
