import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../models/chat_message.dart';
import '../../models/user.dart';
import '../../services/chat_service.dart';
import '../../utils/app_colors.dart';
import '../auth/auth_provider.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final User otherUser;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUser,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Map<String, ChatMessage> _messagesMap = {}; // Dedup by id

  ChatService? _chatService;
  StreamSubscription? _messageSubscription;

  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _currentUserId;

  static const int _messageLimit = 50;
  static const int _maxMessageLength = 2000;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initialize();
  }

  Future<void> _initialize() async {
    final authProvider = context.read<AuthProvider>();
    _currentUserId = authProvider.user?.id;

    await _loadMessages();
    await _initializeChatService();
  }

  Future<void> _initializeChatService() async {
    const pusherKey = String.fromEnvironment('PUSHER_APP_KEY');
    const pusherCluster = String.fromEnvironment('PUSHER_CLUSTER');

    if (pusherKey.isEmpty || pusherCluster.isEmpty) {
      debugPrint('Pusher credentials not provided');
      return;
    }

    try {
      _chatService = ChatService(_apiClient);
      await _chatService!.initialize(
        pusherKey: pusherKey,
        pusherCluster: pusherCluster,
      );
      await _chatService!.subscribe(widget.conversationId);

      _messageSubscription = _chatService!.messageStream.listen((message) {
        if (message.conversationId == widget.conversationId) {
          _handleIncomingMessage(message);
        }
      });
    } catch (e) {
      debugPrint('ChatService init error: $e');
    }
  }

  Future<void> _loadMessages({String? beforeId}) async {
    try {
      if (beforeId == null) {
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
          for (final msg in messages) {
            _messagesMap[msg.id] = msg;
          }
          _isLoading = false;
          _isLoadingMore = false;
        });

        // Mark unread messages as read
        _markUnreadMessagesAsRead();

        if (beforeId == null) {
          _scrollToBottom();
        }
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
    if (!_messagesMap.containsKey(message.id)) {
      setState(() {
        _messagesMap[message.id] = message;
      });

      _scrollToBottom();

      // Mark as read if from other user
      if (message.senderId != _currentUserId) {
        _markMessageAsRead(message.id);
      }
    }
  }

  void _markUnreadMessagesAsRead() {
    final messages = _getSortedMessages();
    for (final msg in messages) {
      if (msg.senderId != _currentUserId && msg.readAt == null) {
        _markMessageAsRead(msg.id);
      }
    }
  }

  Future<void> _markMessageAsRead(String messageId) async {
    try {
      await _apiClient.markMessageRead(messageId);
    } catch (e) {
      debugPrint('Mark read error: $e');
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore) {
      _loadMoreMessages();
    }
  }

  Future<void> _loadMoreMessages() async {
    final messages = _getSortedMessages();
    if (messages.isEmpty) return;

    // Get oldest message id
    final oldestMessage = messages.last;
    await _loadMessages(beforeId: oldestMessage.id);
  }

  List<ChatMessage> _getSortedMessages() {
    final messages = _messagesMap.values.toList();
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages;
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
    if (text.isEmpty || text.length > _maxMessageLength) return;

    setState(() => _isSending = true);

    try {
      final message = await _apiClient.sendMessage(widget.conversationId, text);

      // Add to local state (dedup will handle if event arrives)
      if (mounted) {
        setState(() {
          _messagesMap[message.id] = message;
          _messageController.clear();
          _isSending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim pesan: $e')),
        );
      }
    }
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
                color: isMine ? Colors.white : AppColors.text,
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
                    fontSize: 11,
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.7)
                        : AppColors.textSecondary,
                  ),
                ),
                if (isMine && message.readAt != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '· terbaca',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = _getSortedMessages();
    final messageLength = _messageController.text.length;
    final canSend = messageLength > 0 && messageLength <= _maxMessageLength && !_isSending;

    return Scaffold(
      appBar: AppBar(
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
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.otherUser.name ?? 'Unknown',
                style: const TextStyle(fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline, size: 64, color: AppColors.textSecondary),
                            const SizedBox(height: 16),
                            Text('Gagal memuat pesan', style: Theme.of(context).textTheme.titleMedium),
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
                                    color: AppColors.textSecondary,
                                  ),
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

                              final message = messages[messages.length - 1 - index];
                              final isMine = message.senderId == _currentUserId;
                              return _buildMessageBubble(message, isMine);
                            },
                          ),
          ),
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
                      onChanged: (_) => setState(() {}),
                      onSubmitted: canSend ? (_) => _sendMessage() : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: canSend ? AppColors.accentYellow : AppColors.textSecondary,
                    child: IconButton(
                      icon: Icon(
                        _isSending ? Icons.hourglass_empty : Icons.send,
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
    _messageSubscription?.cancel();
    _chatService?.unsubscribe(widget.conversationId);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
