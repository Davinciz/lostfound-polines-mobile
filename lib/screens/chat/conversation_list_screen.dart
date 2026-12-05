import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../api/api_client.dart';
import '../../models/conversation.dart';
import '../../services/chat_service.dart';
import '../../services/unread_badge_notifier.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/network_error_state.dart';
import 'chat_screen.dart';

class ConversationListScreen extends StatefulWidget {
  /// Dipanggil dengan total pesan belum dibaca setiap kali daftar dimuat,
  /// supaya badge ikon Chat di bottom nav tetap sinkron (Design.md §5.6).
  final ValueChanged<int>? onUnreadChanged;
  final double bottomNavigationClearance;

  const ConversationListScreen({
    super.key,
    this.onUnreadChanged,
    this.bottomNavigationClearance = 0,
  });

  @override
  State<ConversationListScreen> createState() => ConversationListScreenState();
}

class ConversationListScreenState extends State<ConversationListScreen>
    with SingleTickerProviderStateMixin {
  late final ApiClient _apiClient = context.read<ApiClient>();
  late final ChatService _chatService = context.read<ChatService>();
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );

  /// Dua daftar terpisah: normal (archived=false) dan arsip (archived=true).
  final Map<bool, _ChatSection> _sections = {
    false: _ChatSection(),
    true: _ChatSection(),
  };

  /// Id conversation dengan aksi (arsip/hapus) berjalan — mencegah aksi ganda.
  final Set<String> _busyIds = {};
  bool _refreshing = false;
  StreamSubscription<dynamic>? _messageSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    // Pesan baru bisa mengubah arsip di server (unarchive otomatis kedua
    // pihak), jadi daftar ikut disegarkan saat event realtime masuk.
    _messageSub = _chatService.messageStream.listen((_) => _loadAll());
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  /// Reload triggered when the Chat tab is selected. Skips when a load is
  /// already in flight so rapid tab switches do not stack requests.
  Future<void> refresh() async {
    await _loadAll();
  }

  Future<void> _loadAll() async {
    if (_refreshing) return;
    _refreshing = true;
    for (final section in _sections.values) {
      section.loading = true;
      section.error = null;
    }
    if (mounted) setState(() {});

    try {
      await Future.wait([_loadSection(false), _loadSection(true)]);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _loadSection(bool archived) async {
    final section = _sections[archived]!;
    try {
      final conversations = await _apiClient.getConversations(
        archived: archived,
      );
      if (!mounted) return;
      setState(() {
        section.items = conversations;
        section.loading = false;
        section.error = null;
      });
      if (!archived) {
        widget.onUnreadChanged?.call(
          conversations.fold<int>(0, (sum, c) => sum + c.unreadCount),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        section.loading = false;
        section.error = e;
      });
    }
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inDays == 0) {
      return DateFormat('HH:mm').format(dateTime);
    } else if (diff.inDays == 1) {
      return 'Kemarin';
    } else if (diff.inDays < 7) {
      return DateFormat('EEEE', 'id_ID').format(dateTime);
    } else {
      return DateFormat('dd/MM/yy').format(dateTime);
    }
  }

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }

  void _openChat(Conversation conversation) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              conversationId: conversation.id,
              claimId: conversation.claimId,
              otherUser: conversation.otherUser,
              reportContext: conversation.reportContext,
              canSend: conversation.canSend,
              readonlyReason: conversation.readonlyReason,
            ),
          ),
        )
        .then((_) {
          // Kembali dari chat: server bisa sudah mengubah arsip/urutan.
          if (mounted) _loadAll();
        });
  }

  Future<void> _showActions(Conversation conversation) async {
    if (_busyIds.contains(conversation.id)) return;
    final archived = conversation.isArchived;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                archived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
              title: Text(archived ? 'Buka arsip' : 'Arsipkan'),
              onTap: () => Navigator.pop(sheetContext, 'toggle'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: AppColors.of(context).danger,
              ),
              title: Text(
                'Hapus',
                style: TextStyle(color: AppColors.of(context).danger),
              ),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'toggle') {
      await _toggleArchive(conversation);
    } else {
      await _confirmAndDelete(conversation);
    }
  }

  Future<void> _toggleArchive(Conversation conversation) async {
    if (_busyIds.contains(conversation.id)) return;
    setState(() => _busyIds.add(conversation.id));
    final wasArchived = conversation.isArchived;
    try {
      if (wasArchived) {
        await _apiClient.unarchiveConversation(conversation.id);
      } else {
        await _apiClient.archiveConversation(conversation.id);
      }
      if (!mounted) return;
      unawaited(context.read<UnreadBadgeNotifier>().refresh());
      AppSnackBar.success(
        context,
        wasArchived ? 'Chat dibuka dari arsip' : 'Chat diarsipkan',
      );
      // Kedua daftar diambil ulang dari server agar tidak ada item/status lama.
      _refreshing = false;
      await _loadAll();
    } catch (e) {
      if (mounted) AppSnackBar.error(context, apiErrorMessage(e));
    } finally {
      _busyIds.remove(conversation.id);
      if (mounted) setState(() {});
    }
  }

  /// Dialog konfirmasi + DELETE. [removeOnSuccess] false dipakai swipe, yang
  /// membiarkan Dismissible menghapus item di `onDismissed`.
  Future<bool> _confirmAndDelete(
    Conversation conversation, {
    bool removeOnSuccess = true,
  }) async {
    if (_busyIds.contains(conversation.id)) return false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus chat?'),
        content: const Text(
          'Chat ini dihapus dari daftar kamu. Lawan bicara tidak terpengaruh. '
          'Riwayat pesan sebelum penghapusan tidak akan tampil lagi untuk kamu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Hapus',
              style: TextStyle(color: AppColors.of(context).danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;

    setState(() => _busyIds.add(conversation.id));
    try {
      await _apiClient.deleteConversation(conversation.id);
      if (!mounted) return false;
      if (removeOnSuccess) _removeLocally(conversation.id);
      unawaited(context.read<UnreadBadgeNotifier>().refresh());
      AppSnackBar.success(context, 'Chat dihapus dari daftar kamu');
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      if (e.response?.statusCode == 409) {
        await _showDeleteBlockedDialog();
      } else {
        AppSnackBar.error(context, apiErrorMessage(e));
      }
      return false;
    } catch (e) {
      if (mounted) AppSnackBar.error(context, apiErrorMessage(e));
      return false;
    } finally {
      _busyIds.remove(conversation.id);
      if (mounted) setState(() {});
    }
  }

  void _removeLocally(String id) {
    setState(() {
      for (final section in _sections.values) {
        section.items.removeWhere((c) => c.id == id);
      }
    });
  }

  Future<void> _showDeleteBlockedDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chat belum bisa dihapus'),
        content: const Text(
          'Chat ini masih terkait claim aktif. Selesaikan atau batalkan claim '
          'terlebih dahulu sebelum menghapus chat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.of(context).primary,
          indicatorColor: AppColors.accentYellow,
          tabs: const [
            Tab(text: 'Chat'),
            Tab(text: 'Arsip'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSection(archived: false),
          _buildSection(archived: true),
        ],
      ),
    );
  }

  Widget _buildSection({required bool archived}) {
    final section = _sections[archived]!;

    if (section.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (section.error != null) {
      if (isNetworkError(section.error!)) {
        return _scrollableState(NetworkErrorState(onRetry: _loadAll));
      }
      return _scrollableState(
        EmptyState(
          icon: Icons.error_outline,
          title: 'Server bermasalah',
          message: apiErrorMessage(section.error!),
          action: ElevatedButton(
            onPressed: _loadAll,
            child: const Text('Coba Lagi'),
          ),
        ),
      );
    }

    if (section.items.isEmpty) {
      return _scrollableState(
        EmptyState(
          icon: archived ? Icons.archive_outlined : Icons.chat_bubble_outline,
          title: archived
              ? 'Belum ada chat diarsipkan'
              : 'Belum ada percakapan',
          message: archived
              ? 'Chat yang kamu arsipkan atau tidak aktif 14 hari muncul di sini'
              : 'Chat akan muncul saat kamu ajukan claim\natau chat dengan pelapor',
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: widget.bottomNavigationClearance == 0
            ? null
            : EdgeInsets.only(bottom: widget.bottomNavigationClearance),
        itemCount: section.items.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final conversation = section.items[index];
          return Dismissible(
            key: ValueKey('conversation-${conversation.id}'),
            direction: _busyIds.contains(conversation.id)
                ? DismissDirection.none
                : DismissDirection.endToStart,
            background: const _SwipeDeleteBackground(),
            confirmDismiss: (_) =>
                _confirmAndDelete(conversation, removeOnSuccess: false),
            onDismissed: (_) => _removeLocally(conversation.id),
            child: Reveal(
              delay: Duration(milliseconds: index.clamp(0, 6) * 40),
              child: _buildTile(conversation),
            ),
          );
        },
      ),
    );
  }

  Widget _scrollableState(Widget child) => ScrollableTabState(
    bottomClearance: widget.bottomNavigationClearance,
    child: child,
  );

  TextStyle _previewStyle(Conversation conversation) => TextStyle(
    color: AppColors.of(context).textSecondary,
    fontSize: 14,
    fontWeight: conversation.unreadCount > 0
        ? FontWeight.w600
        : FontWeight.normal,
  );

  Widget _buildTile(Conversation conversation) {
    final lastMessage = conversation.lastMessage;
    final lastMessageTime = lastMessage != null
        ? _formatTime(lastMessage.createdAt)
        : '';
    final showPhoto =
        lastMessage != null &&
        lastMessage.hasImage &&
        lastMessage.message.trim().isEmpty;
    final busy = _busyIds.contains(conversation.id);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      enabled: !busy,
      leading: CircleAvatar(
        radius: 28,
        backgroundColor: AppColors.of(context).primary,
        child: Text(
          _getInitials(conversation.otherUser.name),
          style: TextStyle(
            color: AppColors.of(context).onPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              conversation.otherUser.name ?? 'Unknown',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _BadgeEntrance(
            child: conversation.isArchived
                ? const Padding(
                    key: ValueKey('archived'),
                    padding: EdgeInsets.only(left: 6),
                    child: _ArchivedBadge(),
                  )
                : null,
          ),
        ],
      ),
      subtitle: showPhoto
          ? Row(
              children: [
                Icon(
                  Icons.photo_camera_outlined,
                  size: 14,
                  color: AppColors.of(context).textSecondary,
                ),
                const SizedBox(width: 4),
                Text('Foto', style: _previewStyle(conversation)),
              ],
            )
          : lastMessage != null
          ? Text(
              lastMessage.message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _previewStyle(conversation),
            )
          : null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            lastMessageTime,
            style: TextStyle(
              fontSize: 12,
              color: conversation.unreadCount > 0
                  ? AppColors.of(context).primary
                  : AppColors.of(context).textSecondary,
            ),
          ),
          _BadgeEntrance(
            child: conversation.unreadCount > 0
                ? Padding(
                    key: ValueKey(
                      'unread-${conversation.id}-${conversation.unreadCount}',
                    ),
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentYellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 20),
                      child: Text(
                        conversation.unreadCount.toString(),
                        style: TextStyle(
                          color: AppColors.onAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : null,
          ),
        ],
      ),
      onTap: busy ? null : () => _openChat(conversation),
      onLongPress: busy ? null : () => _showActions(conversation),
    );
  }
}

class _ChatSection {
  List<Conversation> items = [];
  bool loading = true;
  Object? error;
}

class _BadgeEntrance extends StatelessWidget {
  final Widget? child;

  const _BadgeEntrance({required this.child});

  static const _duration = Duration(milliseconds: 200);

  static Widget _buildTransition(Widget child, Animation<double> animation) {
    // AnimatedSwitcher presents its initial child at full progress.
    if (animation.isCompleted) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.75, end: 1.0),
        duration: _duration,
        curve: Curves.easeOutBack,
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: child,
      );
    }
    return ScaleTransition(
      scale: Tween(
        begin: 0.75,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)).animate(animation),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child ?? const SizedBox.shrink();
    }
    return AnimatedSwitcher(
      duration: _duration,
      layoutBuilder: (currentChild, _) =>
          currentChild ?? const SizedBox.shrink(),
      transitionBuilder: _buildTransition,
      child: child,
    );
  }
}

class _ArchivedBadge extends StatelessWidget {
  const _ArchivedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.of(context).neutralSoft,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'Diarsipkan',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.of(context).textSecondary,
        ),
      ),
    );
  }
}

class _SwipeDeleteBackground extends StatelessWidget {
  const _SwipeDeleteBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.of(context).danger,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Icon(
        Icons.delete_outline,
        color: Theme.of(context).colorScheme.onError,
      ),
    );
  }
}
