import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/claim.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/widgets.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/network_error_state.dart';
import 'claim_detail_screen.dart';

/// Claim Saya (Design.md §5.12).
class MyClaimsScreen extends StatefulWidget {
  const MyClaimsScreen({super.key});

  @override
  State<MyClaimsScreen> createState() => _MyClaimsScreenState();
}

class _MyClaimsScreenState extends State<MyClaimsScreen> {
  late final ApiClient _apiClient = context.read<ApiClient>();
  List<Claim> _claims = [];
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _apiClient.getClaims();
      if (!mounted) return;
      setState(() {
        _claims = response.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Claim Saya',
          style: textTheme.titleLarge?.copyWith(
            color: colors.text,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: colors.primary,
        backgroundColor: colors.surface,
        onRefresh: _load,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final colors = AppColors.of(context);
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: colors.primary));
    }

    if (_error != null) {
      if (isNetworkError(_error!)) {
        return _scrollableState(NetworkErrorState(onRetry: _load));
      }
      final textTheme = Theme.of(context).textTheme;
      return _scrollableState(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.surfaceDecoration(
                context,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, size: 56, color: colors.danger),
                  const SizedBox(height: 16),
                  Text(
                    'Server bermasalah',
                    style: textTheme.titleMedium?.copyWith(color: colors.text),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    apiErrorMessage(_error!),
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: _primaryButtonStyle(context),
                    onPressed: _load,
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_claims.isEmpty) {
      return _scrollableState(
        const EmptyState(
          icon: Icons.assignment_outlined,
          title: 'Belum ada claim',
          message: 'Claim yang kamu ajukan atau terima akan tampil di sini.',
        ),
      );
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _claims.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final claim = _claims[index];
        return Reveal(
          key: ValueKey(claim.id),
          delay: disableAnimations
              ? Duration.zero
              : Duration(milliseconds: index.clamp(0, 5) * 45),
          child: _ClaimCard(
            claim: claim,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ClaimDetailScreen(claim: claim),
                ),
              );
              if (mounted) _load();
            },
          ),
        );
      },
    );
  }

  Widget _scrollableState(Widget child) => CustomScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
  );

  ButtonStyle _primaryButtonStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return ElevatedButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

class _ClaimCard extends StatefulWidget {
  final Claim claim;
  final VoidCallback onTap;

  const _ClaimCard({required this.claim, required this.onTap});

  @override
  State<_ClaimCard> createState() => _ClaimCardState();
}

class _ClaimCardState extends State<_ClaimCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final claim = widget.claim;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final found = claim.foundReport;
    final lost = claim.lostReport;
    final photos = claim.targetsFound ? found?.photoUrls : lost?.photoUrls;
    final photo = photos?.isNotEmpty == true ? photos!.first : null;
    final title = (claim.targetsFound ? found?.title : lost?.title) ?? 'Barang';
    final date = DateFormat('dd MMM yyyy')
        .format(claim.createdAt ?? DateTime.now());

    return AnimatedScale(
      scale: _pressed && !disableAnimations ? 0.98 : 1,
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: AppSurface(
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (pressed) {
            setState(() {
              _pressed = pressed;
            });
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    height: 56,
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(date, style: Theme.of(context).textTheme.bodySmall),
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
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.of(context).neutralSoft,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 20,
          color: AppColors.of(context).textSecondary,
        ),
      ),
    );
  }
}
