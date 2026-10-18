import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../services/building_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

/// Filter pencarian (Design.md §5.7). Disimpan sebagai satu objek agar
/// bottom-sheet bisa mengedit salinan lalu baru diterapkan saat "Terapkan".
class _SearchFilter {
  String? jenis; // 'hilang' / 'ditemukan' / null = semua
  Set<String> categories = {};
  String? status; // pending / claimed / returned / closed
  String? buildingId;
  DateTimeRange? dateRange;

  bool get isEmpty =>
      jenis == null &&
      categories.isEmpty &&
      status == null &&
      buildingId == null &&
      dateRange == null;
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<LostReport> _lostReports = [];
  List<FoundReport> _foundReports = [];
  bool _isLoading = false;
  bool _hasSearched = false;

  _SearchFilter _filter = _SearchFilter();

  /// Riwayat pencarian sesi ini saja (tidak dipersistensikan).
  final List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    // Auto-focus saat tab Cari dibuka (Design.md §5.7).
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    _focusNode.unfocus();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      if (!_recent.contains(query)) {
        _recent.insert(0, query);
        if (_recent.length > 6) _recent.removeLast();
      }
    });

    try {
      // Filter kategori/status/gedung/tanggal diterapkan di klien karena
      // endpoint hanya mendukung satu nilai kategori (lihat catatan GAP).
      final lostRes = await _apiClient.getLostReports(search: query);
      final foundRes = await _apiClient.getFoundReports(search: query);
      if (!mounted) return;
      setState(() {
        _lostReports = lostRes.data;
        _foundReports = foundRes.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppSnackBar.error(context, 'Gagal mencari: ${e.toString()}');
    }
  }

  void _clear() {
    _searchController.clear();
    setState(() {
      _hasSearched = false;
      _lostReports = [];
      _foundReports = [];
    });
  }

  bool _statusMatch(String status) =>
      _filter.status == null || _filter.status == status;

  bool _categoryMatch(String category) =>
      _filter.categories.isEmpty || _filter.categories.contains(category);

  bool _buildingMatch(String? buildingId) =>
      _filter.buildingId == null || _filter.buildingId == buildingId;

  bool _dateMatch(DateTime date) {
    final range = _filter.dateRange;
    if (range == null) return true;
    final d = DateTime(date.year, date.month, date.day);
    final start = DateTime(range.start.year, range.start.month, range.start.day);
    final end = DateTime(range.end.year, range.end.month, range.end.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  List<LostReport> get _filteredLost =>
      (_filter.jenis == 'ditemukan')
          ? const []
          : _lostReports
              .where((r) =>
                  _categoryMatch(r.category) &&
                  _statusMatch(r.status.toJson()) &&
                  _buildingMatch(r.buildingId) &&
                  _dateMatch(r.lostDate))
              .toList();

  List<FoundReport> get _filteredFound =>
      (_filter.jenis == 'hilang')
          ? const []
          : _foundReports
              .where((r) =>
                  _categoryMatch(r.category) &&
                  _statusMatch(r.status.toJson()) &&
                  _buildingMatch(r.buildingId) &&
                  _dateMatch(r.foundDate))
              .toList();

  Future<void> _openFilterSheet() async {
    final draft = _SearchFilter()
      ..jenis = _filter.jenis
      ..categories = {..._filter.categories}
      ..status = _filter.status
      ..buildingId = _filter.buildingId
      ..dateRange = _filter.dateRange;

    List<dynamic> buildings = [];
    try {
      buildings = await BuildingService(_apiClient.dio).getBuildings();
    } catch (_) {
      // Dropdown gedung disembunyikan bila master data gagal dimuat.
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 16),
                _sheetLabel(ctx, 'Jenis'),
                Wrap(
                  spacing: 8,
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
                const SizedBox(height: 16),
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
                const SizedBox(height: 16),
                _sheetLabel(ctx, 'Status'),
                RadioGroup<String?>(
                  groupValue: draft.status,
                  onChanged: (v) => setSheet(() => draft.status = v),
                  child: Column(
                    children: [
                      for (final entry in AppColors.reportStatusLabels.entries)
                        RadioListTile<String?>(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: entry.key,
                          title: Text(entry.value),
                        ),
                      const RadioListTile<String?>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: null,
                        title: Text('Semua'),
                      ),
                    ],
                  ),
                ),
                if (buildings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _sheetLabel(ctx, 'Gedung'),
                  DropdownButtonFormField<String?>(
                    initialValue: draft.buildingId,
                    decoration: const InputDecoration(hintText: 'Pilih gedung'),
                    items: [
                      const DropdownMenuItem(
                          value: null, child: Text('Semua gedung')),
                      for (final b in buildings)
                        DropdownMenuItem(
                            value: b.id as String,
                            child: Text(b.name as String)),
                    ],
                    onChanged: (v) => setSheet(() => draft.buildingId = v),
                  ),
                ],
                const SizedBox(height: 8),
                _sheetLabel(ctx, 'Rentang Tanggal'),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: ctx,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setSheet(() => draft.dateRange = picked);
                  },
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(
                    draft.dateRange == null
                        ? 'Pilih rentang'
                        : '${draft.dateRange!.start.toLocal().toString().substring(0, 10)} – ${draft.dateRange!.end.toLocal().toString().substring(0, 10)}',
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheet(() => draft
                          ..jenis = null
                          ..categories = {}
                          ..status = null
                          ..buildingId = null
                          ..dateRange = null),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() => _filter = draft);
                          Navigator.pop(ctx);
                          if (_hasSearched) _search();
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
    );
  }

  Widget _sheetLabel(BuildContext ctx, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(ctx).textTheme.titleMedium),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari berdasarkan judul...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: _clear,
                              )
                            : null,
                      ),
                      onSubmitted: (_) => _search(),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Filter',
                    onPressed: _openFilterSheet,
                    icon: Icon(
                      Icons.tune,
                      color: _filter.isEmpty ? AppColors.text : AppColors.primary,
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
    if (!_hasSearched) {
      if (_recent.isEmpty) {
        return const EmptyState(
          icon: Icons.search,
          title: 'Cari barang hilang atau ditemukan',
          message: 'Masukkan kata kunci seperti judul barang',
        );
      }

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Pencarian Terakhir',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _recent)
                ActionChip(
                  label: Text(q),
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
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    final lost = _filteredLost;
    final found = _filteredFound;

    if (lost.isEmpty && found.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        title: 'Tidak ditemukan hasil untuk pencarian ini',
        message: 'Coba kata kunci atau filter lain',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (lost.isNotEmpty) ...[
          SectionHeader(title: 'Barang Hilang (${lost.length})'),
          for (final r in lost)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ReportCard(
                title: r.title,
                isLost: true,
                status: r.status,
                locationName: r.locationName,
                createdAt: r.createdAt,
                photoUrl: r.photoUrls.isNotEmpty ? r.photoUrls.first : null,
                code: r.code,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LostReportDetailScreen(report: r),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (found.isNotEmpty) ...[
          SectionHeader(title: 'Barang Ditemukan (${found.length})'),
          for (final r in found)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ReportCard(
                title: r.title,
                isLost: false,
                status: r.status,
                locationName: r.locationName,
                createdAt: r.createdAt,
                photoUrl: r.photoUrls.isNotEmpty ? r.photoUrls.first : null,
                code: r.code,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FoundReportDetailScreen(report: r),
                  ),
                ),
              ),
            ),
        ],
      ],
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.accentYellow : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}