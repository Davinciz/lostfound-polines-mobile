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
  late final ApiClient _apiClient;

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
    _apiClient = context.read<ApiClient>();
    _loadMyLostReports();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  // Endpoint: GET /lost-reports?mine=1&status=pending (scoped ke reporter).
  // Backend membatasi per_page maks 50, jadi halaman diambil sampai habis.
  Future<void> _loadMyLostReports() async {
    setState(() {
      _isLoadingLost = true;
      _loadError = null;
    });

    try {
      final all = <LostReport>[];
      var page = 1;
      while (true) {
        final response = await _apiClient.getLostReports(
          mine: true,
          status: 'pending',
          page: page,
          perPage: 50,
        );
        all.addAll(response.data);
        if (page >= response.lastPage) break;
        page++;
      }

      if (mounted) {
        setState(() {
          _myLostReports = all;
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
      appBar: AppBar(title: const Text('Ajukan Claim')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFoundReportCard(context),
              const SizedBox(height: 24),
              Text(
                'Laporan hilang kamu',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              _buildLostReportSelector(context, hasPendingLost),
              const SizedBox(height: 24),
              Text(
                'Jelaskan ciri khusus/alasan klaim',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  hintText:
                      'Contoh: Ada goresan di sudut kanan dan stiker di belakang...',
                ),
                maxLines: 5,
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
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LoadingButton(
                text: 'Kirim Pengajuan Claim',
                onPressed: _isSubmitting ? () {} : _submitClaim,
                isLoading: _isSubmitting,
                disabled: _isSubmitting ||
                    _isLoadingLost ||
                    _loadError != null ||
                    !hasPendingLost,
              ),
              const SizedBox(height: 8),
              Text(
                'Setelah diajukan, kamu bisa menghubungi penemu lewat tombol '
                'Chat di detail laporan. Admin menyetujui claim setelahnya.',
                // TODO(ui-gap): conversation belum dibuat otomatis oleh
                // ClaimController::store; tombol Chat baru tersedia di detail.
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFoundReportCard(BuildContext context) {
    final report = widget.foundReport;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutralSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: report.photoUrls.isNotEmpty
                  ? Image.network(
                      report.photoUrls.first,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const _PhotoFallback(),
                    )
                  : const _PhotoFallback(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Barang ditemukan',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  report.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (report.id.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    report.id,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loadError!,
            style: const TextStyle(color: AppColors.danger),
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
          Text(
            'Kamu belum punya laporan hilang berstatus pending.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LostReportFormScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Belum lapor? Buat laporan hilang dulu'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<LostReport>(
          initialValue: _selectedLostReport,
          decoration: const InputDecoration(hintText: 'Pilih laporan hilang'),
          items: _myLostReports.map((r) {
            final dateStr = DateFormat('dd MMM yyyy').format(r.lostDate);
            return DropdownMenuItem<LostReport>(
              value: r,
              child: Text(
                '${r.title} • $dateStr',
                overflow: TextOverflow.ellipsis,
              ),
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
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.check_circle, color: AppColors.success),
      title: Text(r.title),
      subtitle: Text(
        DateFormat('dd MMM yyyy').format(r.lostDate),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
