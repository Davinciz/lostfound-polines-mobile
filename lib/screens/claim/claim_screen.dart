import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../models/claim.dart';
import '../../models/lost_report.dart';
import '../../models/found_report.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import '../laporan/lost_report_form_screen.dart';

class ClaimScreen extends StatefulWidget {
  final FoundReport foundReport;

  const ClaimScreen({
    super.key,
    required this.foundReport,
  });

  @override
  State<ClaimScreen> createState() => _ClaimScreenState();
}

class _ClaimScreenState extends State<ClaimScreen> {
  final ApiClient _apiClient = ApiClient();

  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _isSubmitting = false;
  bool _isLoadingLost = true;
  String? _loadError;
  List<LostReport> _myLostReports = [];
  LostReport? _selectedLostReport;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMyLostReports();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  // Endpoint: GET /lost-reports?status=pending (tidak ada endpoint "laporan saya").
  // Filter di sisi Flutter berdasarkan reporterId == id user yang sedang login.
  Future<void> _loadMyLostReports() async {
    setState(() {
      _isLoadingLost = true;
      _loadError = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      final userId = authProvider.user?.id ?? '';

      final response = await _apiClient.getLostReports(status: 'pending');
      final mine = response.data.where((r) => r.reporterId == userId).toList();

      if (mounted) {
        setState(() {
          _myLostReports = mine;
          _isLoadingLost = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _loadError = _extractDioMessage(e);
          _isLoadingLost = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = 'Gagal memuat laporan hilang. Silakan coba lagi.';
          _isLoadingLost = false;
        });
      }
    }
  }

  String _extractDioMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
      // Laravel validation errors: data['errors'] adalah Map<String, List>
      final errors = data['errors'];
      if (errors is Map) {
        for (final v in errors.values) {
          if (v is List && v.isNotEmpty) {
            return v.first.toString();
          }
        }
      }
    }
    return e.message ?? 'Terjadi kesalahan jaringan. Silakan coba lagi.';
  }

  Future<void> _submitClaim() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedLostReport == null) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final claim = Claim(
        lostReportId: _selectedLostReport!.id,
        foundReportId: widget.foundReport.id,
        reason: _reasonController.text.trim(),
        status: ClaimStatus.pending,
      );

      await _apiClient.createClaim(claim);

      if (mounted) {
        AppSnackBar.success(context, 'Claim berhasil diajukan!');
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      final msg = _extractDioMessage(e);
      if (mounted) {
        setState(() => _error = msg);
        AppSnackBar.error(context, msg);
      }
    } catch (e) {
      const msg = 'Gagal mengajukan claim. Silakan coba lagi.';
      if (mounted) {
        setState(() => _error = msg);
        AppSnackBar.error(context, msg);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPendingLost = _myLostReports.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajukan Claim'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kartu Barang Ditemukan
              _buildFoundReportCard(context),
              const SizedBox(height: 16),

              // Pilih Laporan Hilang
              const Text(
                'Laporan Hilang Anda',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              _buildLostReportSelector(context, hasPendingLost),
              const SizedBox(height: 24),

              // Alasan
              const Text(
                'Alasan Claim',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Jelaskan mengapa Anda mengklaim barang ini sebagai milik Anda',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Barang ini memiliki karakteristik yang sama...',
                  prefixIcon: Icon(Icons.notes),
                ),
                maxLines: 4,
                maxLength: 1000,
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) {
                    return 'Alasan wajib diisi';
                  }
                  if (v.length < 10) {
                    return 'Alasan minimal 10 karakter';
                  }
                  return null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.rejected),
                ),
              ],
              const SizedBox(height: 32),
              LoadingButton(
                text: 'Kirim Claim',
                onPressed: _isSubmitting ? () {} : _submitClaim,
                isLoading: _isSubmitting,
                disabled: _isSubmitting ||
                    _isLoadingLost ||
                    _loadError != null ||
                    !hasPendingLost,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFoundReportCard(BuildContext context) {
    final report = widget.foundReport;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.looks_two, color: AppColors.primaryLight),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Barang Ditemukan',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                      Text(
                        report.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (report.photoUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  report.photoUrls.first,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 120,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLostReportSelector(BuildContext context, bool hasPendingLost) {
    if (_isLoadingLost) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_loadError != null) {
      return Column(
        children: [
          Text(
            _loadError!,
            style: const TextStyle(color: AppColors.rejected),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadMyLostReports,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      );
    }

    if (!hasPendingLost) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.pending.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.pending.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.pending),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Anda harus membuat laporan hilang terlebih dahulu',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LostReportFormScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Buat Laporan Hilang'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<LostReport>(
          decoration: const InputDecoration(
            hintText: 'Pilih Laporan Hilang Anda',
            prefixIcon: Icon(Icons.search_off),
          ),
          initialValue: _selectedLostReport,
          items: _myLostReports.map((r) {
            final dateStr = DateFormat('dd MMM yyyy').format(r.lostDate);
            return DropdownMenuItem<LostReport>(
              value: r,
              child: Text('${r.title} • ${r.id} ($dateStr)'),
            );
          }).toList(),
          onChanged: (v) {
            setState(() => _selectedLostReport = v);
          },
          validator: (value) {
            if (value == null) {
              return 'Wajib pilih laporan hilang';
            }
            return null;
          },
        ),
        if (_selectedLostReport != null) ...[
          const SizedBox(height: 12),
          _buildSelectedLostCard(context),
        ],
      ],
    );
  }

  Widget _buildSelectedLostCard(BuildContext context) {
    final r = _selectedLostReport!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.looks_one, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Barang Hilang',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                      Text(
                        r.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (r.photoUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  r.photoUrls.first,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 120,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
