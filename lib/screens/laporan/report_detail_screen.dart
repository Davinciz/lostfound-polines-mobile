import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/user.dart';
import '../../services/whatsapp_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/report_filters.dart';
import '../../utils/time_ago.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';
import '../claim/claim_screen.dart';
import 'lost_report_form_screen.dart';

/// Data netral untuk [ReportDetailView], dibangun dari LostReport/FoundReport.
class ReportDetailData {
  final bool isLost;
  final String id;
  final String title;
  final String? code;
  final String description;
  final String category;
  final DateTime eventDate;
  final DateTime? createdAt;
  final List<String> photoUrls;
  final String status;
  final String reporterId;
  final User? reporter;
  final double latitude;
  final double longitude;
  final String? locationName;

  const ReportDetailData({
    required this.isLost,
    required this.id,
    required this.title,
    this.code,
    required this.description,
    required this.category,
    required this.eventDate,
    this.createdAt,
    required this.photoUrls,
    required this.status,
    required this.reporterId,
    this.reporter,
    required this.latitude,
    required this.longitude,
    this.locationName,
  });
}

/// Layar detail barang (Design.md §5.9) untuk laporan hilang & ditemukan.
class ReportDetailView extends StatefulWidget {
  final ReportDetailData data;

  /// Wajib untuk laporan ditemukan (dipakai [ClaimScreen]).
  final FoundReport? foundReport;

  const ReportDetailView({super.key, required this.data, this.foundReport});

  @override
  State<ReportDetailView> createState() => _ReportDetailViewState();
}

class _ReportDetailViewState extends State<ReportDetailView> {
  final ApiClient _apiClient = ApiClient();
  final PageController _pageController = PageController();
  int _page = 0;

  ReportDetailData get data => widget.data;

  bool get _isOwner {
    final userId = context.read<AuthProvider>().user?.id ?? '';
    return data.reporterId == userId && userId.isNotEmpty;
  }

  bool get _hasLocation => data.latitude != 0 || data.longitude != 0;

  Future<void> _openChat() async {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final currentUserId = context.read<AuthProvider>().user?.id;
      final conversation = await _apiClient.createConversation(
        otherUserId: data.reporterId,
        lostReportId: data.isLost ? data.id : null,
        foundReportId: data.isLost ? null : data.id,
        currentUserId: currentUserId,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conversation.id,
            otherUser: conversation.otherUser,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      AppSnackBar.error(context, 'Gagal membuka chat: $e');
    }
  }

  Future<void> _openWhatsApp() async {
    final phone = data.reporter?.whatsapp;
    if (phone == null || phone.isEmpty) return;
    final link = WhatsAppService.generateChatLink(
      phone,
      'Halo, saya ingin bertanya tentang laporan "${data.title}".',
    );
    final ok = await launchUrl(
      Uri.parse(link),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      AppSnackBar.error(context, 'Tidak bisa membuka WhatsApp');
    }
  }

  Future<void> _openClaim() async {
    // Cek dulu apakah user punya laporan hilang (Design.md §5.9).
    try {
      final response = await _apiClient.getLostReports(mine: true);
      if (!mounted) return;
      if (response.data.isEmpty) {
        final goToForm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Buat laporan hilang dulu'),
            content: const Text(
              'Claim harus dikaitkan dengan laporan hilang milikmu. '
              'Buat laporan hilang terlebih dahulu.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Nanti'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Buat Laporan'),
              ),
            ],
          ),
        );
        if (goToForm == true && mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LostReportFormScreen()),
          );
        }
        return;
      }
    } catch (_) {
      // Biarkan ClaimScreen yang menampilkan kondisi gagal muat.
    }

    final foundReport = widget.foundReport;
    if (!mounted || foundReport == null) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClaimScreen(foundReport: foundReport),
      ),
    );
    if (result == true && mounted) {
      AppSnackBar.success(context, 'Data diperbarui');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = data.photoUrls;
    final steps = reportTimeline(data.status);
    final canClaim = !data.isLost && !_isOwner && data.status == 'pending';
    final whatsapp = data.reporter?.whatsapp;
    final showWhatsApp = data.reporter?.waVisible == true &&
        whatsapp != null &&
        whatsapp.isNotEmpty;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 260,
            backgroundColor: AppColors.surface,
            actions: [
              IconButton(
                icon: const Icon(Icons.share_outlined),
                // TODO(ui-gap): share belum tersedia (tidak ada dependency share).
                onPressed: () =>
                    AppSnackBar.info(context, 'Fitur share segera hadir'),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _buildGallery(photos),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ReportTypeLabel(isLost: data.isLost),
                      const SizedBox(width: 8),
                      StatusBadge(status: data.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (data.code != null && data.code!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      data.code!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            letterSpacing: 0.5,
                          ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          data.locationName ?? 'Lokasi tidak diketahui',
                          style:
                              Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${DateFormat('dd MMM yyyy, HH:mm').format(data.eventDate)}'
                        ' · ${timeAgo(data.createdAt ?? data.eventDate)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  if (_hasLocation) ...[
                    const SizedBox(height: 16),
                    _buildMiniMap(),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Deskripsi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Dilaporkan oleh',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InitialsAvatar(name: data.reporter?.name),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          data.reporter?.name ?? 'Anonim',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      if (_isOwner) const _OwnerTag(),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Riwayat Status',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ..._buildTimeline(context, steps),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isOwner ? null : _buildBottomBar(canClaim, showWhatsApp),
    );
  }

  Widget _buildGallery(List<String> photos) {
    if (photos.isEmpty) {
      return Container(
        color: AppColors.neutralSoft,
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 64,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: photos.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => Image.network(
            photos[i],
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              color: AppColors.neutralSoft,
              child: const Center(
                child: Icon(Icons.image_not_supported_outlined, size: 64),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 12,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < photos.length; i++)
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page
                        ? AppColors.surface
                        : AppColors.surface.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMiniMap() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 160,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(data.latitude, data.longitude),
            initialZoom: 16,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.campuslostfound.mobile',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(data.latitude, data.longitude),
                  width: 40,
                  height: 40,
                  child: const Icon(
                    Icons.location_on,
                    color: AppColors.primary,
                    size: 36,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildTimeline(
    BuildContext context,
    List<ReportTimelineStep> steps,
  ) {
    return [
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(top: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: steps[i].reached
                          ? AppColors.primary
                          : AppColors.surface,
                      border: Border.all(
                        color: steps[i].reached
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                  ),
                  if (i < steps.length - 1)
                    Container(
                      width: 2,
                      height: 26,
                      color: steps[i + 1].reached
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  steps[i].label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: steps[i].reached
                            ? AppColors.text
                            : AppColors.textSecondary,
                        fontWeight:
                            steps[i].reached ? FontWeight.w600 : FontWeight.w400,
                      ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _buildBottomBar(bool canClaim, bool showWhatsApp) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openChat,
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Chat'),
                  ),
                ),
                if (showWhatsApp) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openWhatsApp,
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                ],
              ],
            ),
            if (!data.isLost) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: canClaim ? _openClaim : null,
                  icon: const Icon(Icons.assignment_ind, size: 18),
                  label: Text(
                    canClaim
                        ? 'Ajukan Claim'
                        : 'Status: ${AppColors.reportStatusLabels[data.status] ?? data.status}',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OwnerTag extends StatelessWidget {
  const _OwnerTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Laporan Anda',
        style: TextStyle(
          color: AppColors.primary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
