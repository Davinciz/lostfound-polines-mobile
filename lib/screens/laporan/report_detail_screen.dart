import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../models/user.dart';
import '../../services/whatsapp_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/report_filters.dart';
import '../../utils/time_ago.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';
import '../claim/claim_screen.dart';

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

  /// Wajib untuk laporan hilang (dipakai [ClaimScreen]).
  final LostReport? lostReport;

  const ReportDetailView({
    super.key,
    required this.data,
    this.foundReport,
    this.lostReport,
  });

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

  Future<void> _openClaimForFound() async {
    final foundReport = widget.foundReport;
    if (!mounted || foundReport == null) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClaimScreen.forFoundReport(foundReport),
      ),
    );
    if (result == true && mounted) {
      AppSnackBar.success(context, 'Data diperbarui');
    }
  }

  Future<void> _openClaimForLost() async {
    final lostReport = widget.lostReport;
    if (!mounted || lostReport == null) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ClaimScreen.forLostReport(lostReport)),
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
    final canClaimFound = !data.isLost && !_isOwner && data.status == 'pending';
    final canClaimLost = data.isLost && !_isOwner && data.status == 'pending';
    final whatsapp = data.reporter?.whatsapp;
    final showWhatsApp =
        data.reporter?.waVisible == true &&
        whatsapp != null &&
        whatsapp.isNotEmpty;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 306,
            backgroundColor: AppColors.bg,
            leadingWidth: 80,
            leading: Padding(
              padding: const EdgeInsets.only(left: 24, top: 6, bottom: 6),
              child: IconButton.filled(
                tooltip: 'Kembali',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.primary,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(36),
                ),
                child: _buildGallery(photos),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Reveal(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ReportKindBadge(isLost: data.isLost),
                        StatusBadge(status: data.status),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      data.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(height: 1.28),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [
                        if (data.code?.isNotEmpty == true) data.code!,
                        timeAgo(data.createdAt ?? data.eventDate),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 18),
                    if (data.category.trim().isNotEmpty) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kategori',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              AppColors.categoryLabels[data.category] ??
                                  data.category,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      data.description,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.65,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_hasLocation)
                      _buildMiniMap()
                    else
                      Text(
                        data.locationName ?? 'Lokasi tidak diketahui',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        InitialsAvatar(name: data.reporter?.name, size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Dilaporkan oleh',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                data.reporter?.name ?? 'Nama tidak tersedia',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_isOwner) const _OwnerTag(),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      formatDate(data.eventDate, withTime: true),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Riwayat Status',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    ..._buildTimeline(context, steps),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isOwner
          ? null
          : _buildBottomBar(canClaimFound, canClaimLost, showWhatsApp),
    );
  }

  Widget _buildGallery(List<String> photos) {
    if (photos.isEmpty) {
      return Container(
        color: AppColors.photoPlaceholder,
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
              color: AppColors.photoPlaceholder,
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

  Widget _buildMiniMap() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: 140,
      child: Stack(
        children: [
          FlutterMap(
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
                    width: 36,
                    height: 36,
                    child: const CircleAvatar(
                      backgroundColor: AppColors.accentYellow,
                      child: Icon(
                        Icons.location_on_outlined,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 26,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  data.locationName?.trim().isNotEmpty == true
                      ? data.locationName!
                      : 'Lokasi laporan',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            bottom: 2,
            right: 6,
            child: ColoredBox(
              color: AppColors.surface,
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      ),
    ),
  );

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
                    fontWeight: steps[i].reached
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _buildBottomBar(
    bool canClaimFound,
    bool canClaimLost,
    bool showWhatsApp,
  ) {
    final canClaim = data.isLost ? canClaimLost : canClaimFound;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _openChat,
                    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Tooltip(
                      message: 'Chat',
                      child: Icon(Icons.chat_bubble_outline, size: 22),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ElevatedButton(
                    onPressed: canClaim
                        ? (data.isLost ? _openClaimForLost : _openClaimForFound)
                        : null,
                    child: Text(
                      canClaim
                          ? (data.isLost
                                ? 'Aku Menemukan Barang Ini'
                                : 'Ajukan Claim')
                          : 'Status: ' +
                                (AppColors.reportStatusLabels[data.status] ??
                                    data.status),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
            if (showWhatsApp)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  onPressed: _openWhatsApp,
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text('WhatsApp'),
                ),
              ),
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
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
