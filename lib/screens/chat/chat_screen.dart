import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';

import '../../api/api_client.dart';
import '../../models/chat_message.dart';
import '../../models/message_read_event.dart';
import '../../models/claim.dart';
import '../../widgets/claim_actions.dart';
import '../../utils/api_error.dart';
import '../../models/user.dart';
import '../../models/conversation.dart';
import '../../services/chat_service.dart';
import '../../services/message_store.dart';
import '../../services/notification_router.dart';
import '../../services/typing_controller.dart';
import '../../services/unread_badge_notifier.dart';
import '../../utils/app_colors.dart';
import '../auth/auth_provider.dart';
import '../claim/claim_detail_screen.dart';
import '../../widgets/chat_report_reference.dart';
import '../../widgets/quick_reply_chips.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String? claimId;
  final User otherUser;
  final ConversationReport? reportContext;
  final bool canSend;
  final String? readonlyReason;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUser,
    this.reportContext,
    this.claimId,
    this.canSend = true,
    this.readonlyReason,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with RouteAware, WidgetsBindingObserver {
  ModalRoute<dynamic>? _notificationRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _notificationRoute) return;
    notificationRouteObserver.unsubscribe(this);
    _notificationRoute = route;
    if (route != null) notificationRouteObserver.subscribe(this, route);
  }

  @override
  void didPush() => activeChatTracker.activate(this, widget.conversationId);

  @override
  void didPopNext() => activeChatTracker.activate(this, widget.conversationId);

  @override
  void didPushNext() => activeChatTracker.deactivate(this);

  @override
  void didPop() => activeChatTracker.deactivate(this);

  late final ApiClient _apiClient;
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  String _draftText = '';

  late final MessageStore _store = MessageStore(pageSize: _messageLimit);

  ChatService? _chatService;
  final Object _subscriptionOwner = Object();
  UnreadBadgeNotifier? _unreadBadge;
  TypingController? _typing;
  StreamSubscription<ChatTypingEvent>? _typingSubscription;
  StreamSubscription<ChatMessage>? _messageSubscription;
  StreamSubscription<List<ChatMessage>>? _syncSubscription;
  StreamSubscription<MessageReadEvent>? _messageReadSubscription;
  Timer? _readDebounce;
  Future<void>? _markReadInFlight;
  bool _markReadAgain = false;

  ConversationReport? _reportContext;
  bool _openingReport = false;
  Claim? _claim;
  String? _claimError;
  String? _serverReadonlyReason;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _error;
  String? _currentUserId;

  static const int _messageLimit = 50;
  static const int _maxMessageLength = 2000;
  static final Random _secureRandom = Random.secure();

  String? get _effectiveReadonlyReason {
    if (_serverReadonlyReason != null) return _serverReadonlyReason;
    if (_claim?.status == ClaimStatus.rejected ||
        _claim?.status == ClaimStatus.withdrawn) {
      return 'claim_closed';
    }
    if (!widget.canSend) {
      return widget.readonlyReason == 'user_blocked'
          ? 'user_blocked'
          : 'claim_closed';
    }
    return null;
  }

  bool get _canSendMessages => _effectiveReadonlyReason == null;

  bool get _showQuickReplies {
    final claim = _claim;
    return _canSendMessages &&
        claim != null &&
        claim.status == ClaimStatus.pending &&
        claim.isReceiver(_currentUserId) &&
        claim.claimantId == widget.otherUser.id;
  }

  String _readOnlyMessage(String reason) => reason == 'user_blocked'
      ? 'Akunmu sedang dibatasi sehingga tidak bisa mengirim pesan.'
      : 'Chat ini sudah ditutup karena claim telah ditolak atau dicabut.';

  String? _readonlyReasonFromError(Object error) {
    if (error is! DioException || error.response?.statusCode != 422) {
      return null;
    }
    final data = error.response?.data;
    final reason = data is Map ? data['reason'] : null;
    return reason == 'claim_closed' || reason == 'user_blocked'
        ? reason as String
        : null;
  }

  Widget _buildReadOnlyBanner(String reason) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.neutralSoft,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            const Icon(Icons.lock_outline, color: AppColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(child: Text(_readOnlyMessage(reason))),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _apiClient = context.read<ApiClient>();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _messageController.addListener(_onDraftChanged);
    _reportContext = widget.reportContext;
    _initialize();
    if (widget.claimId != null) _loadClaim();
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _typing?.enabled = _canSendMessages;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleMarkConversationRead();
    }
  }

  Future<void> _loadClaim() async {
    try {
      final claim = await _apiClient.getClaim(widget.claimId!);
      _applyClaim(claim);
    } catch (e) {
      if (mounted) setState(() => _claimError = apiErrorMessage(e));
    }
  }

  void _applyClaim(Claim claim) {
    if (!mounted) return;
    setState(() {
      _claim = claim;
      _claimError = null;
    });
    _typing?.enabled = _canSendMessages;
  }

  void _onDraftChanged() {
    if (_draftText == _messageController.text) return;
    _draftText = _messageController.text;
    _typing?.onTextChanged(_draftText);
    setState(() {});
  }

  Future<void> _openReport() async {
    final reference = _reportContext;
    if (reference == null || _openingReport) return;
    setState(() => _openingReport = true);
    try {
      final Widget screen;
      if (reference.isLost) {
        final report = await _apiClient.getLostReport(reference.id);
        screen = LostReportDetailScreen(report: report);
      } else {
        final report = await _apiClient.getFoundReport(reference.id);
        screen = FoundReportDetailScreen(report: report);
      }
      if (!mounted) return;
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => screen));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Detail barang tidak dapat dimuat. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingReport = false);
    }
  }

  Future<void> _initialize() async {
    _currentUserId = context.read<AuthProvider>().user?.id;
    _unreadBadge = context.read<UnreadBadgeNotifier?>();
    final chat = _chatService = context.read<ChatService>();
    final conversationId = widget.conversationId;
    final userId = _currentUserId;

    // Subscribe first so messages arriving during the initial load are not
    // lost; dedup by id handles the overlap.
    await chat.subscribe(conversationId, owner: _subscriptionOwner);
    if (!mounted) return; // dispose already released this route's ownership.
    if (userId != null && userId.isNotEmpty) {
      final typing = _typing = TypingController(
        myUserId: userId,
        enabled: _canSendMessages,
        sendTyping: (isTyping) => chat.sendTyping(
          conversationId,
          owner: _subscriptionOwner,
          userId: userId,
          isTyping: isTyping,
        ),
      );
      _typingSubscription = chat.typingStream.listen((event) {
        if (event.conversationId == conversationId &&
            event.userId == widget.otherUser.id) {
          typing.onRemoteTyping(event.userId, event.isTyping);
        }
      });
    }
    _messageSubscription = chat.messageStream.listen((message) {
      if (message.conversationId == widget.conversationId) {
        _handleIncomingMessage(message);
      }
    });
    _syncSubscription = chat.syncStream.listen(_handleSyncedMessages);
    _messageReadSubscription = chat.messageReadStream.listen(
      _handleMessageRead,
    );

    await _loadMessages();
  }

  Future<void> _loadMessages({String? beforeId}) async {
    final isInitial = beforeId == null;
    try {
      if (isInitial) {
        setState(() {
          _isLoading = true;
          _error = null;
        });
      } else {
        setState(() => _isLoadingMore = true);
      }

      final messages = await _apiClient.getMessages(
        widget.conversationId,
        limit: _messageLimit,
        beforeId: beforeId,
      );

      if (mounted) {
        setState(() {
          _store.addPage(messages);
          _isLoading = false;
          _isLoadingMore = false;
        });

        if (isInitial) _scheduleMarkConversationRead();

        if (isInitial) _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  void _handleIncomingMessage(ChatMessage message) {
    final wasKnown = _store.contains(message.id);
    final changed = _store.mergeIncomingMessage(
      message,
      currentUserId: _currentUserId ?? '',
    );
    if (!changed) return;
    setState(() {
      // The store already merged the event; rebuild the message list.
    });
    if (wasKnown) return;
    _scrollToBottom();
    if (message.senderId != _currentUserId) {
      _scheduleMarkConversationRead();
    }
  }

  /// Merge a resync batch silently: no scroll jump; mark-read only for
  /// messages that were actually new.
  void _handleSyncedMessages(List<ChatMessage> messages) {
    final relevant = messages
        .where((m) => m.conversationId == widget.conversationId)
        .toList();
    if (relevant.isEmpty) return;
    final hasNewIncoming = relevant.any(
      (message) =>
          !_store.contains(message.id) && message.senderId != _currentUserId,
    );
    setState(() {
      _store.merge(relevant);
    });
    if (hasNewIncoming) {
      _scheduleMarkConversationRead();
    }
  }

  void _handleMessageRead(MessageReadEvent event) {
    final currentUserId = _currentUserId;
    if (event.conversationId != widget.conversationId ||
        currentUserId == null ||
        event.readerId == currentUserId) {
      return;
    }
    setState(() {
      _store.applyReadEvent(event, currentUserId: currentUserId);
    });
  }

  void _scheduleMarkConversationRead() {
    if (!mounted) return;
    _readDebounce?.cancel();
    _readDebounce = Timer(const Duration(milliseconds: 500), () {
      _readDebounce = null;
      _markConversationRead();
    });
  }

  Future<void> _markConversationRead() async {
    if (_markReadInFlight != null) {
      _markReadAgain = true;
      return;
    }
    final request = _patchConversationRead(
      _apiClient,
      widget.conversationId,
      _unreadBadge,
    );
    _markReadInFlight = request;
    try {
      await request;
    } finally {
      _markReadInFlight = null;
      if (mounted && _markReadAgain) {
        _markReadAgain = false;
        _scheduleMarkConversationRead();
      }
    }
  }

  static Future<void> _patchConversationRead(
    ApiClient api,
    String conversationId,
    UnreadBadgeNotifier? unreadBadge, {
    Future<void>? after,
  }) async {
    if (after != null) await after;
    try {
      await api.markConversationRead(conversationId);
      unawaited(unreadBadge?.refresh());
    } catch (_) {
      debugPrint('Gagal menandai percakapan sudah dibaca.');
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _store.hasMore) {
      _loadMoreMessages();
    }
  }

  Future<void> _loadMoreMessages() async {
    if (!_store.hasMore) return;
    final cursor = _store.oldestId; // oldest loaded message
    if (cursor == null) return;
    await _loadMessages(beforeId: cursor);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (!_canSendMessages || text.isEmpty || text.length > _maxMessageLength) {
      return;
    }

    final now = DateTime.now();
    final localMessage = ChatMessage(
      id: _newLocalMessageId(),
      conversationId: widget.conversationId,
      senderId: _currentUserId ?? '',
      message: text,
      createdAt: now,
      updatedAt: now,
      deliveryStatus: MessageDeliveryStatus.sending,
    );
    setState(() {
      _store.merge([localMessage]);
    });
    _typing?.onMessageSent();
    _messageController.clear();
    _scrollToBottom();
    await _deliverMessage(localMessage);
  }

  String _newLocalMessageId() {
    String hex(int count) => List.generate(
      count,
      (_) => _secureRandom.nextInt(16).toRadixString(16),
    ).join();

    final variant = (8 + _secureRandom.nextInt(4)).toRadixString(16);
    return 'local-${hex(8)}-${hex(4)}-4${hex(3)}-$variant${hex(3)}-${hex(12)}';
  }

  Future<void> _deliverMessage(ChatMessage localMessage) async {
    try {
      final serverMessage = await _apiClient.sendMessage(
        widget.conversationId,
        localMessage.message,
      );
      if (!mounted) return;
      setState(() {
        _store.replaceLocalWithServer(localMessage.id, serverMessage);
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      final readonlyReason = _readonlyReasonFromError(error);
      final isReadOnly = readonlyReason != null;
      setState(() {
        _store.setDeliveryStatus(
          localMessage.id,
          isReadOnly
              ? MessageDeliveryStatus.failedReadOnly
              : MessageDeliveryStatus.failed,
        );
        if (readonlyReason != null) {
          _serverReadonlyReason = readonlyReason;
        }
      });
      _typing?.enabled = _canSendMessages;
    }
  }

  Future<void> _retryMessage(ChatMessage message) async {
    if (!mounted ||
        !_canSendMessages ||
        message.deliveryStatus != MessageDeliveryStatus.failed) {
      return;
    }
    setState(() {
      _store.setDeliveryStatus(message.id, MessageDeliveryStatus.sending);
    });

    try {
      final latestMessages = await _apiClient.getMessages(
        widget.conversationId,
        limit: _messageLimit,
      );
      if (!mounted) return;
      final now = DateTime.now();
      final duplicate =
          latestMessages
              .where(
                (candidate) =>
                    candidate.senderId == _currentUserId &&
                    candidate.message == message.message &&
                    now.difference(candidate.createdAt).abs() <=
                        const Duration(minutes: 1),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (duplicate.isNotEmpty) {
        setState(() {
          _store.replaceLocalWithServer(message.id, duplicate.first);
        });
        _scrollToBottom();
        return;
      }
      if (!_canSendMessages) {
        setState(() {
          _store.setDeliveryStatus(message.id, MessageDeliveryStatus.failed);
        });
        return;
      }
      await _deliverMessage(
        message.copyWith(deliveryStatus: MessageDeliveryStatus.sending),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _store.setDeliveryStatus(message.id, MessageDeliveryStatus.failed);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pesan belum dapat diperiksa: ${apiErrorMessage(error)}',
          ),
        ),
      );
    }
  }

  void _deleteFailedMessage(ChatMessage message) {
    if (message.deliveryStatus == MessageDeliveryStatus.sending) return;
    setState(() => _store.remove(message.id));
  }

  String _formatMessageTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  Widget _buildMessageBubble(ChatMessage message, bool isMine) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        decoration: BoxDecoration(
          color: isMine ? AppColors.primary : AppColors.surface,
          border: isMine ? null : Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.message,
              style: TextStyle(
                color: isMine ? AppColors.onPrimary : AppColors.text,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatMessageTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: isMine
                        ? AppColors.onPrimary.withValues(alpha: 0.7)
                        : AppColors.textSecondary,
                  ),
                ),
                if (isMine && message.readAt != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '· terbaca',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.onPrimary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
            if (isMine &&
                message.deliveryStatus != MessageDeliveryStatus.sent) ...[
              const SizedBox(height: 4),
              _buildDeliveryStatus(message),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryStatus(ChatMessage message) {
    final isSending = message.deliveryStatus == MessageDeliveryStatus.sending;
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          isSending ? Icons.schedule : Icons.error_outline,
          size: 14,
          color: isSending ? AppColors.onPrimary : AppColors.danger,
        ),
        Text(
          isSending ? 'Mengirim' : 'Gagal mengirim',
          style: TextStyle(
            fontSize: 12,
            color: isSending
                ? AppColors.onPrimary.withValues(alpha: 0.7)
                : AppColors.danger,
          ),
        ),
        if (_canSendMessages &&
            message.deliveryStatus == MessageDeliveryStatus.failed) ...[
          TextButton(
            onPressed: () => _retryMessage(message),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onPrimary,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Coba lagi'),
          ),
        ],
        if (message.deliveryStatus != MessageDeliveryStatus.sending) ...[
          TextButton(
            onPressed: () => _deleteFailedMessage(message),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onPrimary,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = _store.sortedDesc;
    final messageLength = _messageController.text.length;
    final readonlyReason = _effectiveReadonlyReason;
    final canSend =
        readonlyReason == null &&
        messageLength > 0 &&
        messageLength <= _maxMessageLength;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (_claim != null)
            IconButton(
              tooltip: 'Detail Claim',
              icon: const Icon(Icons.assignment_outlined),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ClaimDetailScreen(claim: _claim!),
                  ),
                );
                if (mounted) await _loadClaim();
              },
            ),
        ],
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary,
              child: Text(
                ((widget.otherUser.name ?? '').isNotEmpty)
                    ? (widget.otherUser.name ?? '')[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.otherUser.name ?? 'Unknown',
                    style: const TextStyle(fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (readonlyReason == null && _typing != null)
                    ValueListenableBuilder<bool>(
                      valueListenable: _typing!.peerTyping,
                      builder: (context, isTyping, child) =>
                          isTyping ? child! : const SizedBox.shrink(),
                      child: const Text(
                        'mengetik...',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_claim != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: ClaimActions(
                  claim: _claim!,
                  userId: _currentUserId,
                  api: _apiClient,
                  onReloaded: _applyClaim,
                ),
              ),
            ),
          if (_claimError != null)
            ListTile(
              title: Text(_claimError!),
              trailing: IconButton(
                tooltip: 'Muat ulang claim',
                onPressed: _loadClaim,
                icon: const Icon(Icons.refresh),
              ),
            ),
          if (_reportContext != null)
            ChatReportReferenceCard(
              reference: _reportContext!,
              onTap: _openingReport ? null : _openReport,
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 64,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Gagal memuat pesan',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => _loadMessages(),
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  )
                : messages.isEmpty
                ? Center(
                    child: Text(
                      'Belum ada pesan\nKirim pesan pertamamu!',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (_isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (_isLoadingMore && index == messages.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      final message = messages[index];
                      final isMine = message.senderId == _currentUserId;
                      return _buildMessageBubble(message, isMine);
                    },
                  ),
          ),
          if (_showQuickReplies)
            QuickReplyChips(
              templates: kQuickReplyTemplates,
              onSelected: (template) {
                if (_showQuickReplies) {
                  applyQuickReply(_messageController, _messageFocus, template);
                }
              },
            ),
          if (readonlyReason != null)
            _buildReadOnlyBanner(readonlyReason)
          else
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        focusNode: _messageFocus,
                        maxLines: null,
                        maxLength: _maxMessageLength,
                        decoration: InputDecoration(
                          hintText: 'Ketik pesan...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          counterText: messageLength > _maxMessageLength - 100
                              ? '$messageLength/$_maxMessageLength'
                              : '',
                        ),
                        onSubmitted: canSend ? (_) => _sendMessage() : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: canSend
                          ? AppColors.accentYellow
                          : AppColors.textSecondary,
                      child: IconButton(
                        icon: Icon(
                          Icons.send,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        onPressed: canSend ? _sendMessage : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    notificationRouteObserver.unsubscribe(this);
    activeChatTracker.deactivate(this);
    _messageSubscription?.cancel();
    _syncSubscription?.cancel();
    _messageReadSubscription?.cancel();
    _typingSubscription?.cancel();
    _typing?.dispose();
    final flushRead = _readDebounce != null || _markReadAgain;
    _readDebounce?.cancel();
    _readDebounce = null;
    _markReadAgain = false;
    if (flushRead) {
      unawaited(
        _patchConversationRead(
          _apiClient,
          widget.conversationId,
          _unreadBadge,
          after: _markReadInFlight,
        ),
      );
    }
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      _chatService?.unsubscribe(
        widget.conversationId,
        owner: _subscriptionOwner,
      ),
    );
    _messageController.removeListener(_onDraftChanged);
    _messageController.dispose();
    _messageFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
