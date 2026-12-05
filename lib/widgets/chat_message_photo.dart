import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import '../api/api_client.dart';
import '../screens/auth/auth_provider.dart';
import '../utils/app_colors.dart';

class ChatMessagePhoto extends StatefulWidget {
  const ChatMessagePhoto({
    super.key,
    required this.messageId,
    required this.imageUrl,
    required this.accountId,
    required this.sessionRevision,
  });

  final String messageId;
  final String imageUrl;
  final String? accountId;
  final int sessionRevision;

  @override
  State<ChatMessagePhoto> createState() => _ChatMessagePhotoState();
}

class _ChatMessagePhotoState extends State<ChatMessagePhoto> {
  late Future<ChatImageAccess?> _access;

  @override
  void initState() {
    super.initState();
    _access = _loadAccess();
  }

  @override
  void didUpdateWidget(covariant ChatMessagePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.messageId != widget.messageId ||
        oldWidget.accountId != widget.accountId ||
        oldWidget.sessionRevision != widget.sessionRevision) {
      _access = _loadAccess();
    }
  }

  Future<ChatImageAccess?> _loadAccess() async {
    if (!_isActive(context.read<AuthProvider>())) return null;
    return context.read<ApiClient>().chatImageAccess(
      widget.messageId,
      widget.imageUrl,
    );
  }

  bool _isActive(AuthProvider auth) =>
      auth.user?.id == widget.accountId &&
      auth.isSessionActive(widget.sessionRevision);

  @override
  Widget build(BuildContext context) {
    final accountId = widget.accountId;
    final revision = widget.sessionRevision;
    final tag = 'chat-photo-$accountId-$revision-${widget.messageId}';
    bool isActive(AuthProvider auth) =>
        auth.user?.id == accountId && auth.isSessionActive(revision);

    final active = context.select<AuthProvider, bool>(isActive);
    if (!active) return const SizedBox.shrink();
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: FutureBuilder<ChatImageAccess?>(
          future: _access,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _PhotoPlaceholder(loading: true);
            }
            final access = snapshot.data;
            if (access == null) return const _PhotoPlaceholder();
            return Semantics(
              button: true,
              label: 'Buka foto',
              child: GestureDetector(
                onTap: () => _showViewer(context, access, tag, isActive),
                child: _photoHero(
                  context,
                  tag,
                  _networkPhoto(access, fit: BoxFit.cover),
                  isActive: isActive,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showViewer(
    BuildContext context,
    ChatImageAccess access,
    String tag,
    bool Function(AuthProvider) isActive,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) {
          final active = context.select<AuthProvider, bool>(isActive);
          return Scaffold(
            // Keep a dark surround for photos in either theme.
            backgroundColor: AppColors.primary,
            appBar: AppBar(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              leading: IconButton(
                tooltip: 'Tutup foto',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            body: active
                ? SizedBox.expand(
                    child: InteractiveViewer(
                      child: _photoHero(
                        context,
                        tag,
                        _networkPhoto(access, fit: BoxFit.contain),
                        isActive: isActive,
                      ),
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }

  Widget _photoHero(
    BuildContext context,
    String tag,
    Widget child, {
    required bool Function(AuthProvider) isActive,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(
      tag: tag,
      flightShuttleBuilder: (_, _, _, _, toHeroContext) {
        final photo = (toHeroContext.widget as Hero).child;
        // The shuttle lives in the navigator overlay during the flight.
        return Builder(
          builder: (context) => context.select<AuthProvider, bool>(isActive)
              ? photo
              : const SizedBox.shrink(),
        );
      },
      child: child,
    );
  }

  Widget _networkPhoto(ChatImageAccess access, {required BoxFit fit}) {
    return CachedNetworkImage(
      imageUrl: access.url,
      httpHeaders: access.headers,
      cacheKey: access.cacheKey,
      fit: fit,
      placeholder: (_, _) => const _PhotoPlaceholder(loading: true),
      errorWidget: (_, _, _) => const _PhotoPlaceholder(),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({this.loading = false});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Shimmer.fromColors(
        baseColor: AppColors.of(context).neutralSoft,
        highlightColor: AppColors.of(context).surface,
        child: ColoredBox(color: AppColors.of(context).neutralSoft),
      );
    }
    return ColoredBox(
      color: AppColors.of(context).neutralSoft,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          semanticLabel: 'Foto gagal dimuat',
        ),
      ),
    );
  }
}
