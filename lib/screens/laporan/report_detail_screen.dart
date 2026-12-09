import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/found_report.dart';
import '../../models/lost_report.dart';
import '../../models/user.dart';
import '../../services/maps_service.dart';
import '../../services/unread_badge_notifier.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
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
  TextStyle get _metadataStyle => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.of(context).textSecondary,
  );
  TextStyle get _sectionLabelStyle => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.of(context).textSecondary,
  );
  TextStyle get _sectionValueStyle => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.of(context).text,
  );
  TextStyle get _descriptionStyle => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.6,
    color: AppColors.of(context).text,
  );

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
    final auth = context.read<AuthProvider>();
    final revision = auth.sessionRevision;
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    unawaited(navigator.push(progress));

    try {
      final conversation = await context.read<ApiClient>().createConversation(
        otherUserId: data.reporterId,
        lostReportId: data.isLost ? data.id : null,
        foundReportId: data.isLost ? null : data.id,
        currentUserId: auth.user?.id,
      );
      if (progress.isActive) navigator.removeRoute(progress);
      if (!mounted || !auth.isSessionActive(revision)) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conversation.id,
            otherUser: conversation.otherUser,
            reportContext: conversation.reportContext,
            canSend: conversation.canSend,
            readonlyReason: conversation.readonlyReason,
          ),
        ),
      );
      if (mounted) {
        final unreadBadge = context.read<UnreadBadgeNotifier>();
        unawaited(() async {
          try {
            await unreadBadge.refresh();
          } catch (_) {}
        }());
      }
    } catch (e) {
      if (progress.isActive) navigator.removeRoute(progress);
      if (!mounted || !auth.isSessionActive(revision)) return;
      AppSnackBar.error(context, 'Gagal membuka chat: $e');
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
    final canClaimFound = !data.isLost && !_isOwner && data.status == 'pending';
    final canClaimLost = data.isLost && !_isOwner && data.status == 'pending';

    final colors = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Laporan'),
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).pop(),
          style: IconButton.styleFrom(
            foregroundColor: colors.text,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
            ),
          ),
          icon: const Icon(Icons.arrow_back),
        ),
        flexibleSpace: DecoratedBox(
          key: const ValueKey('report-detail-header-surface'),
          decoration:
              AppTheme.surfaceDecoration(
                context,
                borderRadius: BorderRadius.zero,
              ).copyWith(
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 306,
              child: ClipRRect(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Reveal(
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
                              ?.copyWith(height: 1.25),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          [
                            if (data.code?.isNotEmpty == true) data.code!,
                            timeAgo(data.createdAt ?? data.eventDate),
                          ].join(' · '),
                          style: _metadataStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      _buildSectionCard(
                        _buildSummary(),
                        delay: const Duration(milliseconds: 40),
                      ),
                      _buildSectionCard(
                        delay: const Duration(milliseconds: 80),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Deskripsi', style: _sectionLabelStyle),
                            const SizedBox(height: 8),
                            Text(data.description, style: _descriptionStyle),
                          ],
                        ),
                      ),
                      _buildSectionCard(
                        _buildLocation(),
                        delay: const Duration(milliseconds: 120),
                      ),
                      _buildSectionCard(
                        _buildReporter(),
                        delay: const Duration(milliseconds: 160),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _isOwner
          ? null
          : _buildBottomBar(canClaimFound, canClaimLost),
    );
  }

  Widget _buildSectionCard(Widget child, {required Duration delay}) => Reveal(
    delay: delay,
    child: DecoratedBox(
      decoration: AppTheme.surfaceDecoration(
        context,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );

  Widget _buildSummary() => Column(
    children: [
      if (data.category.trim().isNotEmpty) ...[
        _buildSummaryRow(
          'Kategori',
          AppColors.categoryLabels[data.category] ?? data.category,
        ),
        Divider(height: 20, color: AppColors.of(context).border),
      ],
      _buildSummaryRow(
        data.isLost ? 'Waktu Kehilangan' : 'Waktu Ditemukan',
        formatDate(data.eventDate, withTime: !data.isLost),
      ),
    ],
  );

  Widget _buildSummaryRow(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Expanded(child: Text(label, style: _sectionLabelStyle)),
      Expanded(
        child: Text(value, textAlign: TextAlign.end, style: _sectionValueStyle),
      ),
    ],
  );

  Widget _buildLocation() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Text(
        data.isLost ? 'Lokasi Kehilangan' : 'Lokasi Penemuan',
        style: _sectionLabelStyle,
      ),
      if (_hasLocation) ...[
        _buildMiniMap(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: BorderRadius.all(Radius.circular(18)),
            border: Border.fromBorderSide(
              BorderSide(color: AppColors.of(context).border),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              data.locationName?.trim().isNotEmpty == true
                  ? data.locationName!
                  : 'Lokasi laporan',
              style: _sectionValueStyle,
            ),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => MapsService.openGoogleMaps(
              context: context,
              latitude: data.latitude,
              longitude: data.longitude,
            ),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Buka di Google Maps'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
              ),
            ),
          ),
        ),
      ] else
        Row(
          spacing: 8,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 20,
              color: AppColors.of(context).textSecondary,
            ),
            Expanded(
              child: Text(
                data.locationName ?? 'Lokasi tidak diketahui',
                style: _sectionValueStyle,
              ),
            ),
          ],
        ),
    ],
  );

  Widget _buildReporter() => Row(
    spacing: 12,
    children: [
      InitialsAvatar(name: data.reporter?.name, size: 40),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dilaporkan oleh', style: _sectionLabelStyle),
            Text(
              data.reporter?.name ?? 'Nama tidak tersedia',
              style: _sectionValueStyle,
            ),
            if (_isOwner)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: _OwnerTag(),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _buildGallery(List<String> photos) {
    final tag = 'report-photo-${data.isLost ? 'lost' : 'found'}-${data.id}';
    // Home stays mounted in the tab stack when another tab opens a report.
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final useHero =
        !disableAnimations && ModalRoute.settingsOf(context)?.arguments == tag;
    Widget firstPhoto(Widget photo) =>
        useHero ? Hero(tag: tag, child: photo) : photo;

    if (photos.isEmpty) {
      return firstPhoto(_galleryPlaceholder());
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: photos.length,
          onPageChanged: (i) => setState(() {
            _page = i;
          }),
          itemBuilder: (context, i) {
            final photo = Image.network(
              photos[i],
              fit: BoxFit.contain,
              frameBuilder: fadeInReportPhoto,
              errorBuilder: (_, _, _) => _galleryPlaceholder(),
            );
            return i == 0 ? firstPhoto(photo) : photo;
          },
        ),
        Positioned(
          bottom: 12,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < photos.length; i++)
                AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: i == _page ? 18 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    // A light dot with a dark edge stays visible on the photo.
                    color: i == _page
                        ? AppColors.onPrimary
                        : AppColors.onPrimary.withValues(alpha: 0.5),
                    border: Border.all(color: AppColors.primary),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _galleryPlaceholder() => ColoredBox(
    color: AppColors.of(context).photoPlaceholder,
    child: Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 64,
        color: AppColors.of(context).textSecondary,
      ),
    ),
  );

  Widget _buildMiniMap() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 140,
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
                    width: 36,
                    height: 36,
                    child: const CircleAvatar(
                      backgroundColor: AppColors.accentYellow,
                      child: Icon(
                        Icons.location_on_outlined,
                        color: AppColors.onAccent,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      Text(
        '© OpenStreetMap contributors',
        textAlign: TextAlign.end,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.of(context).textSecondary,
        ),
      ),
    ],
  );

  Widget _buildBottomBar(bool canClaimFound, bool canClaimLost) {
    final canClaim = data.isLost ? canClaimLost : canClaimFound;
    final colors = AppColors.of(context);
    return SafeArea(
      top: false,
      child: DecoratedBox(
        key: const ValueKey('report-detail-bottom-bar-surface'),
        decoration:
            AppTheme.surfaceDecoration(
              context,
              borderRadius: BorderRadius.zero,
            ).copyWith(
              border: Border(top: BorderSide(color: colors.border)),
              boxShadow: [
                BoxShadow(
                  color: colors.text.withValues(alpha: 0.12),
                  offset: const Offset(0, -4),
                  blurRadius: 12,
                ),
              ],
            ),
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
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.buttonRadius,
                          ),
                        ),
                      ),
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
                          ? (data.isLost
                                ? _openClaimForLost
                                : _openClaimForFound)
                          : null,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.buttonRadius,
                          ),
                        ),
                      ),
                      child: Text(
                        canClaim
                            ? (data.isLost
                                  ? 'Aku Menemukan Barang Ini'
                                  : 'Ajukan Claim')
                            : 'Status: ${AppColors.reportStatusLabels[data.status] ?? data.status}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
        color: AppColors.of(context).primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Laporan Anda',
        style: TextStyle(
          color: AppColors.of(context).primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
