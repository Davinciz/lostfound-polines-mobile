import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/claim.dart';
import '../../services/unread_badge_notifier.dart';
import '../../services/whatsapp_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/app_surface.dart';
import '../../utils/api_error.dart';
import '../../utils/time_ago.dart';
import '../../widgets/claim_actions.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';

/// Detail Claim (Design.md §5.13).
class ClaimDetailScreen extends StatefulWidget {
  final Claim claim;

  const ClaimDetailScreen({super.key, required this.claim});

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  late final ApiClient _apiClient = context.read<ApiClient>();
  late Claim _claim = widget.claim;
  bool _isOpeningChat = false;
  int _claimRequestVersion = 0;
  int? _actionRequestVersion;
  late String? _counterpartWhatsapp = widget.claim.counterpartWhatsapp;

  Claim get claim => _claim;

  @override
  void initState() {
    super.initState();
    _reloadClaim(clearWhatsapp: false);
  }

  int _beginClaimRequest({bool clearWhatsapp = true}) {
    final requestVersion = ++_claimRequestVersion;
    if (clearWhatsapp && _counterpartWhatsapp != null) {
      setState(() {
        _counterpartWhatsapp = null;
      });
    }
    return requestVersion;
  }

  void _beginActionRequest() {
    _actionRequestVersion = _beginClaimRequest();
  }

  void _applyActionClaim(Claim fresh) {
    final requestVersion = _actionRequestVersion;
    if (requestVersion == null ||
        !mounted ||
        requestVersion != _claimRequestVersion) {
      return;
    }
    setState(() {
      _claim = fresh;
      _counterpartWhatsapp = null;
    });
  }

  void _applyActionRefresh(Claim fresh) {
    final requestVersion = _actionRequestVersion;
    if (requestVersion == null ||
        !mounted ||
        requestVersion != _claimRequestVersion) {
      return;
    }
    setState(() {
      _claim = fresh;
      _counterpartWhatsapp = fresh.counterpartWhatsapp;
    });
  }

  Future<void> _reloadClaim({bool clearWhatsapp = true}) async {
    final requestVersion = _beginClaimRequest(clearWhatsapp: clearWhatsapp);
    final Claim fresh;
    try {
      fresh = await _apiClient.getClaim(claim.id);
    } catch (_) {
      if (mounted && requestVersion == _claimRequestVersion) {
        setState(() {
          _counterpartWhatsapp = null;
        });
      }
      return;
    }
    if (!mounted || requestVersion != _claimRequestVersion) return;
    setState(() {
      _claim = fresh;
      _counterpartWhatsapp = fresh.counterpartWhatsapp;
    });
  }

  Future<void> _openWhatsApp(String title, String? code) async {
    final phone = _counterpartWhatsapp;
    if (phone == null) return;
    final claimCode = code?.isNotEmpty == true ? ' ($code)' : '';
    await WhatsAppService.openWhatsApp(
      context: context,
      phoneNumber: phone,
      message:
          'Halo, saya ingin membahas claim barang "$title"'
          '$claimCode di Lost&Found.',
    );
  }

  Future<void> _openChat() async {
    if (_isOpeningChat) return;
    final unreadBadge = context.read<UnreadBadgeNotifier>();
    setState(() => _isOpeningChat = true);
    try {
      final currentUserId = context.read<AuthProvider>().user?.id;
      final conversation = await _apiClient.createConversation(
        claimId: claim.id,
        currentUserId: currentUserId,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conversation.id,
            claimId: claim.id,
            otherUser: conversation.otherUser,
            reportContext: conversation.reportContext,
            canSend: conversation.canSend,
            readonlyReason: conversation.readonlyReason,
          ),
        ),
      );
      if (!mounted) return;
      unawaited(() async {
        try {
          await unreadBadge.refresh();
        } catch (_) {}
      }());
      await _reloadClaim();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _isOpeningChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = claim.foundReport;
    final lost = claim.lostReport;
    final photos = claim.targetsFound ? found?.photoUrls : lost?.photoUrls;
    final photo = photos?.isNotEmpty == true ? photos!.first : null;
    final title = (claim.targetsFound ? found?.title : lost?.title) ?? 'Barang';
    final code = claim.targetsFound ? found?.code : lost?.code;
    final createdAt = claim.createdAt ?? DateTime.now();
    final showWhatsapp =
        (claim.status == ClaimStatus.pending ||
            claim.status == ClaimStatus.accepted) &&
        _counterpartWhatsapp?.trim().isNotEmpty == true;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Claim')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Reveal(
            child: AppSurface(
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: photo != null
                            ? Image.network(
                                photo,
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
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          if (code != null && code.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              code,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColors.of(context).textSecondary,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(status: claim.status, kind: StatusKind.claim),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Reveal(
            delay: const Duration(milliseconds: 50),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  label: 'Tanggal pengajuan',
                  value: formatDate(createdAt, withTime: true),
                ),
                if (claim.reason.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Alasan klaim',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    claim.reason,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.of(context).textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (claim.rejectedByAdmin) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.of(context).dangerSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Catatan admin',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: AppColors.of(context).danger),
                  ),
                  const SizedBox(height: 4),
                  Text(claim.adminNote!),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Reveal(
            delay: const Duration(milliseconds: 100),
            child: OutlinedButton.icon(
              onPressed: _isOpeningChat ? null : _openChat,
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('Buka Chat'),
            ),
          ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: showWhatsapp
                ? Reveal(
                    child: OutlinedButton.icon(
                      onPressed: () => _openWhatsApp(title, code),
                      icon: const Icon(Icons.chat_outlined, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Reveal(
            delay: const Duration(milliseconds: 120),
            child: ClaimActions(
              claim: claim,
              userId: context.watch<AuthProvider>().user?.id,
              api: _apiClient,
              onReloaded: _applyActionClaim,
              onReloadStarted: _beginActionRequest,
              onReloadedFromGet: _applyActionRefresh,
            ),
          ),
          AnimatedSize(
            alignment: Alignment.topLeft,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: claim.transferredAt != null
                ? Reveal(
                    delay: const Duration(milliseconds: 160),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 24),
                        Text(
                          'Bukti Serah Terima',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (claim.proofOfTransferPhotoUrl != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              claim.proofOfTransferPhotoUrl!,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    height: 200,
                                    color: AppColors.of(context).neutralSoft,
                                    child: Center(
                                      child: Icon(
                                        Icons.image_not_supported_outlined,
                                        color: AppColors.of(context)
                                            .textSecondary,
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          'Diserahkan pada '
                          '${formatDate(claim.transferredAt!, withTime: true)}'
                          '${claim.transferredBy?.name != null ? ' · Oleh: ${claim.transferredBy!.name}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: AppColors.of(context).textSecondary,
                              ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.of(context).surface,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.of(context).textSecondary,
        ),
      ),
    );
  }
}
