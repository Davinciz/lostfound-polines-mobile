import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../services/whatsapp_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../claim/claim_screen.dart';

class FoundReportDetailScreen extends StatefulWidget {
  final FoundReport report;

  const FoundReportDetailScreen({super.key, required this.report});

  @override
  State<FoundReportDetailScreen> createState() => _FoundReportDetailScreenState();
}

class _FoundReportDetailScreenState extends State<FoundReportDetailScreen> {
  final ApiClient _apiClient = ApiClient();
  bool _isClaiming = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: report.photoUrls.isNotEmpty
                  ? Image.network(
                      report.photoUrls.first,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.image_not_supported, size: 64),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported, size: 64),
                    ),
            ),
            title: Text(report.title),
            actions: [
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: () {},
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          report.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      StatusBadge(status: report.status),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow(
                    context,
                    icon: Icons.category_outlined,
                    color: AppColors.categoryColors[report.category] ?? AppColors.textSecondary,
                    label: 'Kategori',
                    value: AppColors.categoryLabels[report.category] ?? report.category,
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    context,
                    icon: Icons.calendar_today,
                    color: AppColors.textSecondary,
                    label: 'Tanggal Ditemukan',
                    value: DateFormat('dd MMMM yyyy').format(report.foundDate),
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    context,
                    icon: Icons.location_on_outlined,
                    color: AppColors.textSecondary,
                    label: 'Lokasi',
                    value: report.locationName ?? 'Lokasi tidak diketahui',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    context,
                    icon: Icons.person_outline,
                    color: AppColors.textSecondary,
                    label: 'Penemu',
                    value: report.reporter?.name ?? 'Anonymous',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Deskripsi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    report.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 24),
                  if (report.photoUrls.length > 1)
                    Text(
                      'Foto Lainnya (${ report.photoUrls.length - 1 })',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  const SizedBox(height: 8),
                  ...report.photoUrls.skip(1).map((url) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          url,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 150,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.image_not_supported),
                            );
                          },
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: report.reporter?.whatsapp != null &&
                          report.reporter!.waVisible
                      ? () {
                          final phone = report.reporter!.whatsapp!;
                          final message =
                              'Halo, saya menemukan barang yang mirip dengan "${report.title}". ';
                          final link = WhatsAppService.generateChatLink(phone, message);
                          // Open url_launcher
                        }
                      : null,
                  icon: const Icon(Icons.chat),
                  label: const Text('Chat WhatsApp'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: report.status == FoundStatus.pending
                      ? () async {
                          final result = await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ClaimScreen(foundReport: report),
                            ),
                          );
                          if (result == true && mounted) {
                            // Refresh data laporan temuan setelah claim sukses
                            try {
                              await _apiClient.getFoundReport(report.id);
                              if (mounted) {
                                setState(() {});
                                if (!context.mounted) return;
                                AppSnackBar.success(context, 'Data diperbarui');
                              }
                            } catch (_) {}
                          }
                        }
                      : null,
                  icon: const Icon(Icons.assignment_ind),
                  label: const Text('Ini Barang Saya'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
