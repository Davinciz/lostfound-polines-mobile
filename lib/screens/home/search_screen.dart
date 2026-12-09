import 'dart:async';
import 'dart:math' as math;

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
  final bool isActive;
  final double bottomNavigationClearance;

  const SearchScreen({
    super.key,
    this.isActive = true,
    this.bottomNavigationClearance = 0,
  });

  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  late final ApiClient _apiClient = context.read<ApiClient>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  static const _pageSize = 10;
  static const _searchDelay = Duration(milliseconds: 300);

  final ScrollController _resultsController = ScrollController();
  List<_SearchResult> _results = [];
  List<_SearchResult>? _aggregate;
  Timer? _debounce;
  int _requestVersion = 0;
  int _page = 1;
  int _lastPage = 1;
  bool _hasStarted = false;
  bool _isLoading = false;
  Object? _error;

  SearchCriteria _filter = SearchCriteria();
  final List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _loadInitialPage();
  }

  @override
  void didUpdateWidget(SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadInitialPage();
  }

  void _loadInitialPage() {
    if (!widget.isActive || _hasStarted) return;
    _hasStarted = true;
    _loadPage(1);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _resultsController.dispose();
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _isCurrent(int version) => mounted && version == _requestVersion;

  void _changeCriteria({bool debounce = false}) {
    _debounce?.cancel();
    // Invalidate the previous request immediately, even before the timer fires.
    _requestVersion++;
    _aggregate = null;
    setState(() {
      _page = 1;
      _lastPage = 1;
      _results = [];
      _isLoading = true;
      _error = null;
    });
    if (debounce) {
      _debounce = Timer(_searchDelay, () => _loadPage(1));
    } else {
      _loadPage(1);
    }
  }

  void _submit(String value) {
    _focusNode.unfocus();
    final query = value.trim();
    if (query.isNotEmpty) {
      _recent.remove(query);
      _recent.insert(0, query);
      if (_recent.length > 6) _recent.removeLast();
    }
    _changeCriteria();
  }

  Future<void> _loadPage(int page) async {
    final version = ++_requestVersion;
    final query = _searchController.text.trim();
    final filter = _filter;
    final category = filter.categories.length == 1
        ? filter.categories.single
        : null;

    // These criteria cannot be expressed by the report endpoints.
    final needsAggregate =
        filter.jenis == null ||
        filter.categories.length > 1 ||
        filter.buildingId != null ||
        filter.dateRange != null;

    if (_resultsController.hasClients) _resultsController.jumpTo(0);
    setState(() {
      _page = page;
      _isLoading = true;
      _error = null;
    });

    Future<(List<_SearchResult>, int)> fetch(
      bool isLost,
      int page,
      int perPage,
    ) async {
      final search = query.isEmpty ? null : query;
      if (isLost) {
        final response = await _apiClient.getLostReports(
          page: page,
          perPage: perPage,
          status: 'pending',
          search: search,
          category: category,
        );
        return (
          response.data.map(_SearchResult.lost).toList(),
          response.lastPage,
        );
      }
      final response = await _apiClient.getFoundReports(
        page: page,
        perPage: perPage,
        status: 'pending',
        search: search,
        category: category,
      );
      return (
        response.data.map(_SearchResult.found).toList(),
        response.lastPage,
      );
    }

    bool matches(_SearchResult report) =>
        report.status.name == 'pending' &&
        filter.matches(
          category: report.category,
          status: report.status.name,
          buildingId: report.buildingId,
          date: report.date,
        );

    Future<List<_SearchResult>> fetchAll(bool isLost) async {
      final reports = <_SearchResult>[];
      var sourcePage = 1;
      while (_isCurrent(version)) {
        final (items, lastPage) = await fetch(
          isLost,
          sourcePage,
          filter.jenis == null ? 50 : _pageSize,
        );
        reports.addAll(items.where(matches));
        if (sourcePage >= lastPage) break;
        sourcePage++;
      }
      return reports;
    }

    try {
      final List<_SearchResult> results;
      final int lastPage;
      if (needsAggregate) {
        var aggregate = _aggregate;
        if (aggregate == null) {
          final sources = await Future.wait([
            if (filter.allowsLost) fetchAll(true),
            if (filter.allowsFound) fetchAll(false),
          ], eagerError: true);
          if (!_isCurrent(version)) return;
          final seen = <String>{};
          aggregate =
              [
                for (final report in sources.expand((source) => source))
                  if (seen.add(report.tag)) report,
              ]..sort((a, b) {
                final newest = b.createdAt.compareTo(a.createdAt);
                return newest != 0 ? newest : a.tag.compareTo(b.tag);
              });
          _aggregate = aggregate;
        }
        lastPage = math.max(1, (aggregate.length / _pageSize).ceil());
        results = aggregate
            .skip((page - 1) * _pageSize)
            .take(_pageSize)
            .toList();
      } else {
        final (items, serverLastPage) = await fetch(
          filter.allowsLost,
          page,
          _pageSize,
        );
        if (!_isCurrent(version)) return;
        lastPage = math.max(1, serverLastPage);
        if (page > lastPage) {
          await _loadPage(lastPage);
          return;
        }
        results = items.where(matches).toList();
      }

      setState(() {
        _results = results;
        _lastPage = lastPage;
        _isLoading = false;
      });
    } catch (error) {
      if (!_isCurrent(version)) return;
      // Stop a second source from requesting more pages after an error.
      _requestVersion++;
      setState(() {
        _isLoading = false;
        _error = error;
      });
    }
  }

  void _clear() {
    _searchController.clear();
    _changeCriteria();
  }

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
                      key: ValueKey(draft.buildingId),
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
                            _filter = draft;
                            Navigator.pop(ctx);
                            _focusNode.unfocus();
                            _changeCriteria();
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
                        onSubmitted: _submit,
                        onChanged: (_) => _changeCriteria(debounce: true),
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
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: colors.primary,
          semanticsLabel: 'Memuat laporan',
        ),
      );
    }

    void retry() => _loadPage(_page);
    if (_error != null) {
      if (isNetworkError(_error!)) {
        return _scrollableState(NetworkErrorState(onRetry: retry));
      }
      return _scrollableState(
        EmptyState(
          icon: Icons.error_outline,
          title: 'Server bermasalah',
          message: apiErrorMessage(_error!),
          action: ElevatedButton(
            style: _primaryButtonStyle(context),
            onPressed: retry,
            child: const Text('Coba Lagi'),
          ),
        ),
      );
    }

    final showRecent =
        _searchController.text.trim().isEmpty && _recent.isNotEmpty;
    final browsing = _searchController.text.trim().isEmpty && _filter.isEmpty;
    if (_results.isEmpty && _lastPage == 1 && !showRecent) {
      return _scrollableState(
        EmptyState(
          icon: Icons.search_off,
          title: browsing
              ? 'Cari barang hilang atau ditemukan'
              : 'Tidak ditemukan hasil untuk pencarian ini',
          message: browsing
              ? 'Belum ada laporan aktif'
              : 'Coba kata kunci atau filter lain',
        ),
      );
    }

    return ListView(
      controller: _resultsController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        math.max(16, widget.bottomNavigationClearance),
      ),
      children: [
        if (showRecent) ...[
          SectionHeader(title: 'Pencarian Terakhir'),
          Wrap(
            spacing: 8,
            children: [
              for (final q in _recent)
                ActionChip(
                  label: Text(q),
                  onPressed: () {
                    _searchController.text = q;
                    _submit(q);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (browsing && _results.isNotEmpty)
          SectionHeader(title: 'Cari barang hilang atau ditemukan'),
        for (final (index, report) in _results.indexed)
          _resultCard(index, report),
        if (_lastPage > 1) _buildPagination(context),
      ],
    );
  }

  Widget _buildPagination(BuildContext context) {
    final colors = AppColors.of(context);
    final first = (_page - 1).clamp(1, math.max(1, _lastPage - 2)).toInt();
    final last = math.min(first + 2, _lastPage);

    return Center(
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconButton(
            tooltip: 'Halaman sebelumnya',
            onPressed: _page > 1 ? () => _loadPage(_page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          for (var page = first; page <= last; page++)
            Semantics(
              selected: page == _page,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: page == _page
                      ? colors.onPrimary
                      : colors.text,
                  backgroundColor: page == _page ? colors.primary : null,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  if (_page != page) _loadPage(page);
                },
                child: Text('$page', semanticsLabel: 'Halaman $page'),
              ),
            ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            onPressed: _page < _lastPage ? () => _loadPage(_page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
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

  Widget _resultCard(int index, _SearchResult report) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Reveal(
      key: ValueKey(report.tag),
      delay: disableAnimations
          ? Duration.zero
          : Duration(milliseconds: index.clamp(0, 5) * 45),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ReportCard(
          title: report.title,
          isLost: report.isLost,
          status: report.status,
          locationName: report.locationName,
          createdAt: report.createdAt,
          photoUrl: report.photos.firstOrNull,
          code: report.code,
          heroTag: report.tag,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              settings: RouteSettings(arguments: report.tag),
              builder: report.detail,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchResult {
  final String tag;
  final String title;
  final bool isLost;
  final Enum status;
  final String category;
  final String? buildingId;
  final DateTime date;
  final String? locationName;
  final DateTime createdAt;
  final List<String> photos;
  final String? code;
  final WidgetBuilder detail;

  const _SearchResult({
    required this.tag,
    required this.title,
    required this.isLost,
    required this.status,
    required this.category,
    required this.buildingId,
    required this.date,
    required this.locationName,
    required this.createdAt,
    required this.photos,
    required this.code,
    required this.detail,
  });

  factory _SearchResult.lost(LostReport report) => _SearchResult(
    tag: 'report-photo-lost-${report.id}',
    title: report.title,
    isLost: true,
    status: report.status,
    category: report.category,
    buildingId: report.buildingId,
    date: report.lostDate,
    locationName: report.locationName,
    createdAt: report.createdAt,
    photos: report.photoUrls,
    code: report.code,
    detail: (_) => LostReportDetailScreen(report: report),
  );

  factory _SearchResult.found(FoundReport report) => _SearchResult(
    tag: 'report-photo-found-${report.id}',
    title: report.title,
    isLost: false,
    status: report.status,
    category: report.category,
    buildingId: report.buildingId,
    date: report.foundDate,
    locationName: report.locationName,
    createdAt: report.createdAt,
    photos: report.photoUrls,
    code: report.code,
    detail: (_) => FoundReportDetailScreen(report: report),
  );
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
