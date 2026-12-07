import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../utils/api_error.dart';
import '../../services/building_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/report_filters.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/network_error_state.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  final double bottomNavigationClearance;

  const SearchScreen({super.key, this.bottomNavigationClearance = 0});

  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  late final ApiClient _apiClient = context.read<ApiClient>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<LostReport> _lostReports = [];
  List<FoundReport> _foundReports = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  Object? _error;

  SearchCriteria _filter = SearchCriteria();

  /// Riwayat pencarian sesi ini saja (tidak dipersistensikan).
  final List<String> _recent = [];

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Dipanggil MainTab saat tab Cari dipilih — fokus hanya di situ,
  /// bukan saat aplikasi dibuka di Beranda.
  void focusSearch() {
    if (!mounted || _focusNode.hasFocus) return;
    _focusNode.requestFocus();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    // Pencarian boleh tanpa kata kunci asal ada filter aktif.
    if (query.isEmpty && _filter.isEmpty) {
      // Tidak ada kriteria sama sekali → kembali ke riwayat/empty state.
      _focusNode.unfocus();
      setState(() {
        _hasSearched = false;
        _lostReports = [];
        _foundReports = [];
      });
      return;
    }

    _focusNode.unfocus();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _error = null;
      if (query.isNotEmpty && !_recent.contains(query)) {
        _recent.insert(0, query);
        if (_recent.length > 6) _recent.removeLast();
      }
    });

    try {
      // Filter kategori/gedung/tanggal diterapkan di klien karena
      // endpoint hanya mendukung satu nilai kategori (lihat catatan GAP).
      final lostRes = await _apiClient.getLostReports(
        search: query.isEmpty ? null : query,
        status: 'pending',
      );
      final foundRes = await _apiClient.getFoundReports(
        search: query.isEmpty ? null : query,
      );
      if (!mounted) return;
      setState(() {
        _lostReports = lostRes.data;
        _foundReports = foundRes.data;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e;
      });
    }
  }

  void _clear() {
    _searchController.clear();
    _focusNode.requestFocus();
    setState(() {
      _hasSearched = false;
      _lostReports = [];
      _foundReports = [];
    });
  }

  List<LostReport> get _filteredLost => !_filter.allowsLost
      ? const []
      : _lostReports
            .where(
              (r) =>
                  r.status.toJson() == 'pending' &&
                  _filter.matches(
                    category: r.category,
                    status: r.status.toJson(),
                    buildingId: r.buildingId,
                    date: r.lostDate,
                  ),
            )
            .toList();

  List<FoundReport> get _filteredFound => !_filter.allowsFound
      ? const []
      : _foundReports
            .where(
              (r) =>
                  r.status.toJson() == 'pending' &&
                  _filter.matches(
                    category: r.category,
                    status: r.status.toJson(),
                    buildingId: r.buildingId,
                    date: r.foundDate,
                  ),
            )
            .toList();

  Future<void> _openFilterSheet() async {
    final draft = SearchCriteria(
      jenis: _filter.jenis,
      categories: {..._filter.categories},
      buildingId: _filter.buildingId,
      dateRange: _filter.dateRange,
    );

    List<dynamic> buildings = [];
    try {
      buildings = await BuildingService(_apiClient.dio).getBuildings();
    } catch (_) {
      // Dropdown gedung disembunyikan bila master data gagal dimuat.
    }
    if (!mounted) return;

    const sheetRadius = BorderRadius.vertical(
      top: Radius.circular(AppTheme.radiusLg),
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: sheetRadius),
      sheetAnimationStyle: disableAnimations
          ? AnimationStyle.noAnimation
          : null,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DecoratedBox(
          decoration: AppTheme.surfaceDecoration(
            ctx,
            borderRadius: sheetRadius,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              20,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filter',
                    style: Theme.of(ctx).textTheme.titleLarge
                        ?.copyWith(color: AppColors.of(ctx).text),
                  ),
                  const SizedBox(height: 16),
                  _sheetLabel(ctx, 'Jenis'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChipPill(
                        label: 'Semua',
                        selected: draft.jenis == null,
                        onTap: () => setSheet(() => draft.jenis = null),
                      ),
                      FilterChipPill(
                        label: 'Hilang',
                        selected: draft.jenis == 'hilang',
                        onTap: () => setSheet(() => draft.jenis = 'hilang'),
                      ),
                      FilterChipPill(
                        label: 'Ditemukan',
                        selected: draft.jenis == 'ditemukan',
                        onTap: () => setSheet(() => draft.jenis = 'ditemukan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _sheetLabel(ctx, 'Kategori'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final key in AppColors.categoryLabels.keys)
                        _SheetCategoryChip(
                          label: AppColors.categoryLabels[key]!,
                          selected: draft.categories.contains(key),
                          onTap: () => setSheet(() {
                            if (!draft.categories.remove(key)) {
                              draft.categories.add(key);
                            }
                          }),
                        ),
                    ],
                  ),
                  if (buildings.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sheetLabel(ctx, 'Gedung'),
                    DropdownButtonFormField<String?>(
                      initialValue: draft.buildingId,
                      decoration: const InputDecoration(
                        hintText: 'Pilih gedung',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Semua gedung'),
                        ),
                        for (final b in buildings)
                          DropdownMenuItem(
                            value: b.id as String,
                            child: Text(b.name as String),
                          ),
                      ],
                      onChanged: (v) => setSheet(() => draft.buildingId = v),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _sheetLabel(ctx, 'Rentang Tanggal'),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final picked = await showDateRangePicker(
                        context: ctx,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setSheet(() => draft.dateRange = picked);
                      }
                    },
                    icon: const Icon(Icons.date_range_outlined),
                    label: Text(
                      draft.dateRange == null
                          ? 'Pilih rentang'
                          : '${draft.dateRange!.start.toLocal().toString().substring(0, 10)} – ${draft.dateRange!.end.toLocal().toString().substring(0, 10)}',
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.of(ctx).text,
                            side: BorderSide(color: AppColors.of(ctx).border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => setSheet(
                            () => draft
                              ..jenis = null
                              ..categories = {}
                              ..buildingId = null
                              ..dateRange = null,
                          ),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.of(ctx).primary,
                            foregroundColor: AppColors.of(ctx).onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            setState(() => _filter = draft);
                            Navigator.pop(ctx);
                            _search();
                          },
                          child: const Text('Terapkan Filter'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetLabel(BuildContext ctx, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: Theme.of(ctx).textTheme.titleMedium
          ?.copyWith(color: AppColors.of(ctx).text),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        bottom: widget.bottomNavigationClearance == 0,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: AppTheme.surfaceDecoration(
                        context,
                        borderRadius: BorderRadius.circular(
                          AppTheme.inputRadius,
                        ),
                        paintBorder: false,
                      ),
                      child: TextField(
                        controller: _searchController,
                        focusNode: _focusNode,
                        textInputAction: TextInputAction.search,
                        style: TextStyle(color: colors.text),
                        cursorColor: colors.primary,
                        decoration: InputDecoration(
                          filled: false,
                          hintText: 'Cari berdasarkan judul...',
                          hintStyle: TextStyle(color: colors.textSecondary),
                          prefixIcon: Icon(
                            Icons.search,
                            color: colors.textSecondary,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.clear,
                                    color: colors.textSecondary,
                                  ),
                                  onPressed: _clear,
                                )
                              : null,
                        ),
                        onSubmitted: (_) => _search(),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Filter',
                    onPressed: _openFilterSheet,
                    icon: Icon(
                      Icons.tune,
                      color: _filter.isEmpty ? colors.text : colors.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    final colors = AppColors.of(context);
    final padding = EdgeInsets.fromLTRB(
      16,
      16,
      16,
      widget.bottomNavigationClearance == 0
          ? 16
          : widget.bottomNavigationClearance,
    );
    if (!_hasSearched) {
      if (_recent.isEmpty) {
        return _scrollableState(
          const EmptyState(
            icon: Icons.search,
            title: 'Cari barang hilang atau ditemukan',
            message: 'Masukkan kata kunci seperti judul barang',
          ),
        );
      }

      return ListView(
        padding: padding,
        children: [
          Text(
            'Pencarian Terakhir',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: colors.text),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _recent)
                ActionChip(
                  label: Text(q),
                  labelStyle: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  backgroundColor: colors.surface,
                  side: BorderSide(color: colors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  onPressed: () {
                    _searchController.text = q;
                    _search();
                  },
                ),
            ],
          ),
        ],
      );
    }

    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: colors.primary));
    }

    if (_error != null) {
      if (isNetworkError(_error!)) {
        return _scrollableState(NetworkErrorState(onRetry: _search));
      }
      return _scrollableState(
        EmptyState(
          icon: Icons.error_outline,
          title: 'Server bermasalah',
          message: apiErrorMessage(_error!),
          action: ElevatedButton(
            style: _primaryButtonStyle(context),
            onPressed: _search,
            child: const Text('Coba Lagi'),
          ),
        ),
      );
    }

    final lost = _filteredLost;
    final found = _filteredFound;

    if (lost.isEmpty && found.isEmpty) {
      return _scrollableState(
        const EmptyState(
          icon: Icons.search_off,
          title: 'Tidak ditemukan hasil untuk pencarian ini',
          message: 'Coba kata kunci atau filter lain',
        ),
      );
    }

    return ListView(
      padding: padding,
      children: [
        if (lost.isNotEmpty) ...[
          SectionHeader(title: 'Barang Hilang (${lost.length})'),
          for (final (index, report) in lost.indexed)
            _resultCard(
              index: index,
              tag: 'report-photo-lost-${report.id}',
              title: report.title,
              isLost: true,
              status: report.status,
              locationName: report.locationName,
              createdAt: report.createdAt,
              photos: report.photoUrls,
              code: report.code,
              detail: (_) => LostReportDetailScreen(report: report),
            ),
          const SizedBox(height: 8),
        ],
        if (found.isNotEmpty) ...[
          SectionHeader(title: 'Barang Ditemukan (${found.length})'),
          for (final (index, report) in found.indexed)
            _resultCard(
              index: lost.length + index,
              tag: 'report-photo-found-${report.id}',
              title: report.title,
              isLost: false,
              status: report.status,
              locationName: report.locationName,
              createdAt: report.createdAt,
              photos: report.photoUrls,
              code: report.code,
              detail: (_) => FoundReportDetailScreen(report: report),
            ),
        ],
      ],
    );
  }

  Widget _scrollableState(Widget child) => ScrollableTabState(
    bottomClearance: widget.bottomNavigationClearance,
    child: child,
  );

  ButtonStyle _primaryButtonStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return ElevatedButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _resultCard({
    required int index,
    required String tag,
    required String title,
    required bool isLost,
    required Enum status,
    required String? locationName,
    required DateTime? createdAt,
    required List<String> photos,
    required String? code,
    required WidgetBuilder detail,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Reveal(
      key: ValueKey(tag),
      delay: disableAnimations
          ? Duration.zero
          : Duration(milliseconds: index.clamp(0, 5) * 45),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ReportCard(
          title: title,
          isLost: isLost,
          status: status,
          locationName: locationName,
          createdAt: createdAt,
          photoUrl: photos.firstOrNull,
          code: code,
          heroTag: tag,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              settings: RouteSettings(arguments: tag),
              builder: detail,
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip kategori di dalam bottom-sheet filter (aktif = primary-soft, teks hitam).
class _SheetCategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SheetCategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.primarySoft : colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? colors.accentYellow : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
