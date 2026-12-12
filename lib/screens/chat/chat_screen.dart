import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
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
import '../../utils/display_name.dart';
import '../auth/auth_provider.dart';
import '../claim/claim_detail_screen.dart';
import '../../widgets/chat_report_reference.dart';
import '../../widgets/chat_message_photo.dart';
import '../../widgets/quick_reply_chips.dart';
import '../laporan/found_report_detail_screen.dart';
import '../laporan/lost_report_detail_screen.dart';

class _MessageRowKey extends ValueKey<String> {
  const _MessageRowKey(super.value);
}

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
  String _lastTypingText = '';
  File? _draftPhoto;
  bool _pickingPhoto = false;
  final Set<String> _uploadingPhotos = {};
  Future<void> _photoOperations = Future<void>.value();
  late final int _authRevision;

  late final MessageStore _store = MessageStore(pageSize: _messageLimit);
  final Set<String> _pendingMessageEntrances = {};
  final Map<String, String> _reconciledRowIds = {};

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

  bool _canSubmit(String text) {
    return _canSendMessages &&
        !_pickingPhoto &&
        (_draftPhoto != null || text.isNotEmpty) &&
        text.runes.length <= _maxMessageLength;
  }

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
        color: AppColors.of(context).neutralSoft,
        border: Border(top: BorderSide(color: AppColors.of(context).border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Icon(
              Icons.lock_outline,
              color: AppColors.of(context).textSecondary,
            ),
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
    _authRevision = context.read<AuthProvider>().sessionRevision;
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _messageController.addListener(_notifyTypingTextChanged);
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

  void _notifyTypingTextChanged() {
    final text = _messageController.text;
    if (_lastTypingText == text) return;
    _lastTypingText = text;
    _typing?.onTextChanged(text);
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
      onReconciled: (localMessage) {
        _keepMessageRow(localMessage.id, message.id);
        _releaseLocalPhoto(localMessage);
      },
    );
    if (!changed) return;
    setState(() {
      if (!wasKnown && !_reconciledRowIds.containsKey(message.id)) {
        _pendingMessageEntrances.add(message.id);
      }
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

  Future<void> _pickPhoto() async {
    if (!_canSendMessages || _pickingPhoto) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (!mounted || !_canSendMessages || source == null || _pickingPhoto) {
      return;
    }
    setState(() {
      _pickingPhoto = true;
    });
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        requestFullMetadata: false,
      );
      if (picked == null || !mounted || !_canSendMessages) return;
      final cache = await getTemporaryDirectory();
      final path = await compute(_prepareChatPhoto, (
        source: picked.path,
        tempDirectory: cache.path,
      ));
      final photo = File(path);
      if (!mounted || !_canSendMessages) {
        unawaited(_deletePhoto(photo));
        return;
      }
      _removeDraftPhoto();
      setState(() {
        _draftPhoto = photo;
      });
    } on PlatformException catch (error) {
      final denied = const {
        'camera_access_denied',
        'camera_access_restricted',
        'photos_access_denied',
        'photos_access_restricted',
        'photo_access_denied',
        'photo_access_restricted',
      }.contains(error.code);
      _showSendError(
        denied
            ? 'Izin ${source == ImageSource.camera ? 'kamera' : 'galeri'} '
                  'ditolak. Aktifkan izin di pengaturan perangkat.'
            : 'Foto tidak dapat dipilih. Coba lagi.',
      );
    } on FormatException {
      _showSendError('Pilih foto JPG, JPEG, PNG, atau WebP yang bisa dibuka.');
    } on _ChatPhotoTooLarge {
      _showSendError('Ukuran foto melebihi 2 MB setelah dikompres.');
    } catch (_) {
      _showSendError('Foto tidak dapat diproses. Pilih foto lain.');
    } finally {
      if (mounted) {
        setState(() {
          _pickingPhoto = false;
        });
      }
    }
  }

  void _removeDraftPhoto() {
    final photo = _draftPhoto;
    if (photo == null) return;
    setState(() {
      _draftPhoto = null;
    });
    unawaited(_deletePhoto(photo));
  }

  Future<void> _deletePhoto(File photo) async {
    unawaited(FileImage(photo).evict());
    try {
      await photo.delete();
      await photo.parent.delete();
    } on FileSystemException {
      // The app cache can be cleared while a chat is open.
    }
  }

  void _releaseLocalPhoto(ChatMessage message) {
    final path = message.localImagePath;
    if (path != null && !_uploadingPhotos.contains(message.id)) {
      unawaited(_deletePhoto(File(path)));
    }
  }

  void _showSendError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (!_canSubmit(text)) return;

    final now = DateTime.now();
    final localMessage = ChatMessage(
      id: _newLocalMessageId(),
      conversationId: widget.conversationId,
      senderId: _currentUserId ?? '',
      message: text,
      localImagePath: _draftPhoto?.path,
      createdAt: now,
      updatedAt: now,
      deliveryStatus: _draftPhoto == null
          ? MessageDeliveryStatus.sending
          : MessageDeliveryStatus.queued,
    );
    setState(() {
      _draftPhoto = null;
      _store.merge([localMessage]);
      _pendingMessageEntrances.add(localMessage.id);
    });
    _typing?.onMessageSent();
    _messageController.clear();
    _scrollToBottom();
    if (localMessage.hasImage) {
      await _queuePhotoOperation(
        localMessage,
        () => _deliverMessage(localMessage),
      );
    } else {
      await _deliverMessage(localMessage);
    }
  }

  // Realtime has no client-generated id for distinguishing equal captions.
  Future<void> _queuePhotoOperation(
    ChatMessage message,
    Future<void> Function() operation,
  ) {
    final queued = _photoOperations.then((_) async {
      if (!mounted || !_store.contains(message.id)) return;
      setState(() {
        _store.setDeliveryStatus(
          message.id,
          _canSendMessages
              ? MessageDeliveryStatus.sending
              : MessageDeliveryStatus.failedReadOnly,
        );
      });
      if (_canSendMessages) await operation();
    });
    _photoOperations = queued.then<void>((_) {}, onError: (_) {});
    return queued;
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
    final path = localMessage.localImagePath;
    if (path != null) _uploadingPhotos.add(localMessage.id);
    try {
      final serverMessage = await _apiClient.sendMessage(
        widget.conversationId,
        localMessage.message,
        image: path == null ? null : File(path),
      );
      if (!mounted) return;
      setState(() {
        _keepMessageRow(localMessage.id, serverMessage.id);
        _store.replaceLocalWithServer(localMessage.id, serverMessage);
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      final readonlyReason = _readonlyReasonFromError(error);
      if (!_store.contains(localMessage.id) && readonlyReason == null) return;
      final invalidPhoto =
          path != null &&
          (error is FileSystemException ||
              (error is DioException && error.response?.statusCode == 422));
      setState(() {
        _store.setDeliveryStatus(
          localMessage.id,
          readonlyReason != null
              ? MessageDeliveryStatus.failedReadOnly
              : invalidPhoto
              ? MessageDeliveryStatus.failedValidation
              : MessageDeliveryStatus.failed,
        );
        if (readonlyReason != null) {
          _serverReadonlyReason = readonlyReason;
        }
      });
      _typing?.enabled = _canSendMessages;
      if (path != null && readonlyReason == null) {
        _showSendError(_photoSendError(error));
      }
    } finally {
      _uploadingPhotos.remove(localMessage.id);
      if (!mounted || !_store.contains(localMessage.id)) {
        _releaseLocalPhoto(localMessage);
      }
    }
  }

  String _photoSendError(Object error) {
    if (error is DioException) {
      if (error.response?.statusCode == 422) {
        final data = error.response?.data;
        final errors = data is Map ? data['errors'] : null;
        if (errors is Map &&
            errors.containsKey('message') &&
            !errors.containsKey('image')) {
          return 'Caption tidak valid. Gunakan maksimal 2000 karakter.';
        }
        return 'Foto harus berformat JPG, JPEG, PNG, atau WebP dan maksimal 2 MB.';
      }
      if (error.response == null) {
        return 'Tidak bisa terhubung ke server. Periksa koneksi lalu coba lagi.';
      }
    }
    if (error is FileSystemException) {
      return 'File foto tidak tersedia. Pilih foto lagi.';
    }
    return 'Foto gagal dikirim. Coba lagi.';
  }

  Future<void> _retryMessage(ChatMessage message) async {
    if (!mounted ||
        !_canSendMessages ||
        message.deliveryStatus != MessageDeliveryStatus.failed) {
      return;
    }
    setState(() {
      _store.setDeliveryStatus(
        message.id,
        message.hasImage
            ? MessageDeliveryStatus.queued
            : MessageDeliveryStatus.sending,
      );
    });
    if (message.hasImage) {
      await _queuePhotoOperation(message, () => _checkAndRetry(message));
    } else {
      await _checkAndRetry(message);
    }
  }

  Future<void> _checkAndRetry(ChatMessage message) async {
    try {
      final latestMessages = await _apiClient.getMessages(
        widget.conversationId,
        limit: _messageLimit,
      );
      if (!mounted || !_store.contains(message.id)) return;
      final now = DateTime.now();
      final duplicate =
          latestMessages
              .where(
                (candidate) =>
                    candidate.senderId == _currentUserId &&
                    candidate.message == message.message &&
                    candidate.hasImage == message.hasImage &&
                    (!message.hasImage ||
                        (!_store.hasProcessedSend(candidate.id) &&
                            !candidate.createdAt.isBefore(
                              message.createdAt.subtract(
                                const Duration(seconds: 1),
                              ),
                            ))) &&
                    now.difference(candidate.createdAt).abs() <=
                        const Duration(minutes: 1),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (duplicate.isNotEmpty) {
        setState(() {
          _keepMessageRow(message.id, duplicate.first.id);
          _store.replaceLocalWithServer(message.id, duplicate.first);
        });
        _releaseLocalPhoto(message);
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
      if (!mounted || !_store.contains(message.id)) return;
      setState(() {
        _store.setDeliveryStatus(message.id, MessageDeliveryStatus.failed);
      });
      _showSendError(
        message.hasImage
            ? 'Pesan foto belum dapat diperiksa. Periksa koneksi lalu coba lagi.'
            : 'Pesan belum dapat diperiksa: ${apiErrorMessage(error)}',
      );
    }
  }

  void _deleteFailedMessage(ChatMessage message) {
    if (_isSending(message)) return;
    setState(() {
      _store.remove(message.id);
      _pendingMessageEntrances.remove(message.id);
    });
    _releaseLocalPhoto(message);
  }

  // Keep the optimistic bubble mounted when HTTP or Pusher supplies its ID.
  void _keepMessageRow(String localId, String serverId) {
    _reconciledRowIds.putIfAbsent(serverId, () => localId);
    if (_pendingMessageEntrances.remove(localId)) {
      _pendingMessageEntrances.add(serverId);
    }
  }

  String _messageRowId(ChatMessage message) =>
      _reconciledRowIds[message.id] ?? message.id;

  Widget _slideIn({
    Key? key,
    required Widget child,
    required Duration duration,
  }) {
    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: duration == Duration.zero ? 1 : 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        final progress = MediaQuery.disableAnimationsOf(context) ? 1.0 : value;
        return Opacity(
          opacity: progress,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - progress)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  String _formatMessageTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  bool _isSending(ChatMessage message) =>
      message.deliveryStatus == MessageDeliveryStatus.queued ||
      message.deliveryStatus == MessageDeliveryStatus.sending;

  Widget _buildMessageBubble(ChatMessage message, bool isMine) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth:
              MediaQuery.sizeOf(context).width *
              (message.hasImage ? 0.65 : 0.7),
        ),
        decoration: BoxDecoration(
          color: isMine
              ? AppColors.of(context).primary
              : AppColors.of(context).surface,
          border: isMine
              ? null
              : Border.all(color: AppColors.of(context).border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.localImagePath case final path?)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    semanticLabel: 'Foto pesan',
                    errorBuilder: (_, _, _) => Icon(
                      Icons.broken_image_outlined,
                      color: isMine
                          ? AppColors.of(context).onPrimary
                          : AppColors.of(context).text,
                    ),
                  ),
                ),
              )
            else if (message.imageUrl case final url? when url.isNotEmpty)
              ChatMessagePhoto(
                key: ValueKey(message.id),
                messageId: message.id,
                imageUrl: url,
                accountId: _currentUserId,
                sessionRevision: _authRevision,
              ),
            if (message.message.isNotEmpty) ...[
              if (message.hasImage) const SizedBox(height: 6),
              Text(
                message.message,
                style: TextStyle(
                  color: isMine
                      ? AppColors.of(context).onPrimary
                      : AppColors.of(context).text,
                  fontSize: 14,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatMessageTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: isMine
                        ? AppColors.of(context).onPrimary.withValues(alpha: 0.7)
                        : AppColors.of(context).textSecondary,
                  ),
                ),
                if (isMine && message.readAt != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '· terbaca',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.of(context).onPrimary
                          .withValues(alpha: 0.7),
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
    final isSending = _isSending(message);
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(
          isSending ? Icons.schedule : Icons.error_outline,
          size: 14,
          color: AppColors.of(context).onPrimary,
        ),
        Text(
          isSending ? 'Mengirim' : 'Gagal mengirim',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.of(context).onPrimary,
          ),
        ),
        if (_canSendMessages &&
            message.deliveryStatus == MessageDeliveryStatus.failed) ...[
          TextButton(
            onPressed: () => _retryMessage(message),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.of(context).onPrimary,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Coba lagi'),
          ),
        ],
        if (!isSending) ...[
          TextButton(
            onPressed: () => _deleteFailedMessage(message),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.of(context).onPrimary,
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
    final readonlyReason = _effectiveReadonlyReason;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final controlDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final messageIndices = {
      for (final (index, message) in messages.indexed)
        _messageRowId(message): index,
    };

    final scaffold = Scaffold(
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
              backgroundColor: AppColors.of(context).primary,
              child: Text(
                displayInitials(widget.otherUser.name),
                style: TextStyle(
                  color: AppColors.of(context).onPrimary,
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
                      builder: (context, isTyping, child) => AnimatedSwitcher(
                        duration: controlDuration,
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            for (final label in previous)
                              ExcludeSemantics(child: label),
                            ?current,
                          ],
                        ),
                        child: isTyping ? child : const SizedBox.shrink(),
                      ),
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
            _HideWhileKeyboardOpen(
              child: ConstrainedBox(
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
            ),
          if (_claimError != null)
            _HideWhileKeyboardOpen(
              child: ListTile(
                title: Text(_claimError!),
                trailing: IconButton(
                  tooltip: 'Muat ulang claim',
                  onPressed: _loadClaim,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
          if (_reportContext != null)
            _HideWhileKeyboardOpen(
              child: ChatReportReferenceCard(
                reference: _reportContext!,
                onTap: _openingReport ? null : _openReport,
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: AppColors.of(context).textSecondary,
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
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (_isLoadingMore ? 1 : 0),
                    findChildIndexCallback: (key) =>
                        messageIndices[(key as _MessageRowKey).value],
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
                      final animate = _pendingMessageEntrances.remove(
                        message.id,
                      );
                      return _slideIn(
                        key: _MessageRowKey(_messageRowId(message)),
                        duration: animate ? controlDuration : Duration.zero,
                        child: _buildMessageBubble(message, isMine),
                      );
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
                color: AppColors.of(context).surface,
                border: Border(
                  top: BorderSide(color: AppColors.of(context).border),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDraftPreview(controlDuration),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _messageController,
                      child: IconButton(
                        tooltip: 'Lampirkan foto',
                        onPressed: _pickingPhoto ? null : _pickPhoto,
                        icon: _pickingPhoto
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.attach_file),
                      ),
                      builder: (context, draft, attachmentButton) {
                        final messageLength = draft.text.runes.length;
                        final canSend = _canSubmit(draft.text.trim());
                        return Row(
                          children: [
                            attachmentButton!,
                            Expanded(
                              child: TextField(
                                controller: _messageController,
                                focusNode: _messageFocus,
                                minLines: 1,
                                maxLines: 5,
                                maxLength: _maxMessageLength,
                                decoration: InputDecoration(
                                  hintText: _draftPhoto == null
                                      ? 'Ketik pesan...'
                                      : 'Tulis caption (opsional)',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    borderSide: BorderSide(
                                      color: AppColors.of(context).border,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  counterText:
                                      messageLength > _maxMessageLength - 100
                                      ? '$messageLength/$_maxMessageLength'
                                      : '',
                                ),
                                onSubmitted: canSend
                                    ? (_) => _sendMessage()
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedScale(
                              scale: canSend || disableAnimations ? 1 : 0.92,
                              duration: controlDuration,
                              curve: Curves.easeOutCubic,
                              child: AnimatedContainer(
                                duration: controlDuration,
                                curve: Curves.easeOutCubic,
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: canSend
                                      ? AppColors.accentYellow
                                      : AppColors.of(context).disabled,
                                ),
                                child: IconButton(
                                  tooltip: 'Kirim pesan',
                                  icon: Icon(
                                    Icons.send,
                                    color: canSend
                                        ? AppColors.onAccent
                                        : AppColors.of(context).textSecondary,
                                    size: 20,
                                  ),
                                  onPressed: canSend ? _sendMessage : null,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    return _ChatKeyboardState(child: scaffold);
  }

  Widget _buildDraftPreview(Duration entranceDuration) {
    final preview = switch (_draftPhoto) {
      final File photo => _slideIn(
        key: ValueKey(photo.path),
        duration: entranceDuration,
        child: _buildDraftPhoto(photo),
      ),
      null => const SizedBox.shrink(),
    };
    if (entranceDuration == Duration.zero) return preview;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.bottomLeft,
      curve: Curves.easeOutCubic,
      child: preview,
    );
  }

  Widget _buildDraftPhoto(File photo) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            photo,
            width: 64,
            height: 64,
            fit: BoxFit.cover,
            semanticLabel: 'Pratinjau foto',
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          ),
        ),
        IconButton(
          tooltip: 'Hapus lampiran',
          icon: const Icon(Icons.close),
          onPressed: _removeDraftPhoto,
        ),
      ],
    ),
  );

  @override
  void dispose() {
    if (_draftPhoto case final photo?) {
      unawaited(_deletePhoto(photo));
    }
    for (final message in _store.sorted) {
      _releaseLocalPhoto(message);
    }
    _store.clear();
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
    _messageController.removeListener(_notifyTypingTextChanged);
    _messageController.dispose();
    _messageFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}

class _ChatKeyboardState extends StatelessWidget {
  const _ChatKeyboardState({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _ChatKeyboardVisibility(
      keyboardOpen: MediaQuery.viewInsetsOf(context).bottom > 0,
      child: child,
    );
  }
}

class _ChatKeyboardVisibility extends InheritedWidget {
  const _ChatKeyboardVisibility({
    required this.keyboardOpen,
    required super.child,
  });

  final bool keyboardOpen;

  @override
  bool updateShouldNotify(_ChatKeyboardVisibility oldWidget) =>
      oldWidget.keyboardOpen != keyboardOpen;
}

class _HideWhileKeyboardOpen extends StatelessWidget {
  const _HideWhileKeyboardOpen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visibility = context
        .dependOnInheritedWidgetOfExactType<_ChatKeyboardVisibility>()!;
    return Visibility(
      visible: !visibility.keyboardOpen,
      maintainState: true,
      child: child,
    );
  }
}

class _ChatPhotoTooLarge implements Exception {
  const _ChatPhotoTooLarge();
}

Future<String> _prepareChatPhoto(
  ({String source, String tempDirectory}) input,
) async {
  final bytes = await File(input.source).readAsBytes();
  final decoder = img.findDecoderForData(bytes);
  if (decoder is! img.JpegDecoder &&
      decoder is! img.PngDecoder &&
      decoder is! img.WebPDecoder) {
    throw const FormatException();
  }
  final decoded = decoder!.decode(bytes, frame: 0);
  if (decoded == null) throw const FormatException();

  const limit = 1280;
  var image = img.bakeOrientation(decoded);
  image.exif.clear();
  if (max(image.width, image.height) > limit) {
    final scale = limit / max(image.width, image.height);
    image = img.copyResize(
      image,
      width: max(1, (image.width * scale).round()),
      height: max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }

  for (var quality = 80; quality >= 20; quality -= 10) {
    final jpeg = img.encodeJpg(image, quality: quality);
    if (jpeg.length > 2048 * 1024) continue;
    final directory = await Directory(input.tempDirectory)
        .createTemp('chat-photo-');
    final photo = File('${directory.path}${Platform.pathSeparator}image.jpg');
    try {
      await photo.writeAsBytes(jpeg);
      return photo.path;
    } catch (_) {
      // The directory belongs to this attachment alone, including partial writes.
      await directory.delete(recursive: true);
      rethrow;
    }
  }
  throw const _ChatPhotoTooLarge();
}
