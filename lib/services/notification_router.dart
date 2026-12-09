import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../screens/auth/auth_provider.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/claim/claim_detail_screen.dart';
import '../screens/home/main_tab_screen.dart';
import '../utils/api_error.dart';
import '../utils/app_colors.dart';
import '../utils/widgets.dart';

enum NotificationDestination { claim, chat }

class NotificationTarget {
  final NotificationDestination destination;
  final String id;

  const NotificationTarget(this.destination, this.id);
}

/// Only the agreed backend types and non-empty string IDs are accepted.
NotificationTarget? notificationTarget(Map<String, dynamic> data) {
  final NotificationDestination destination;
  final String key;
  switch (data['type']) {
    case 'chat':
      destination = NotificationDestination.chat;
      key = 'conversation_id';
    case 'claim_new':
    case 'claim_accepted':
    case 'claim_rejected':
    case 'claim_withdrawn':
    case 'claim_returned':
      destination = NotificationDestination.claim;
      key = 'claim_id';
    default:
      return null;
  }
  final id = data[key];
  if (id is! String || id.trim().isEmpty) return null;
  return NotificationTarget(destination, id.trim());
}

bool shouldShowNotificationBanner(
  NotificationTarget? target, {
  String? activeConversationId,
}) =>
    target != null &&
    !(target.destination == NotificationDestination.chat &&
        target.id == activeConversationId);

/// Route ownership prevents a covered/disposed chat from clearing another chat.
class ActiveChatTracker {
  Object? _owner;
  String? _conversationId;

  String? get conversationId => _conversationId;

  void activate(Object owner, String id) {
    _owner = owner;
    _conversationId = id;
  }

  void deactivate(Object owner) {
    if (!identical(owner, _owner)) return;
    _owner = null;
    _conversationId = null;
  }
}

final activeChatTracker = ActiveChatTracker();
final notificationRouteObserver = RouteObserver<ModalRoute<dynamic>>();

class NotificationRouter {
  NotificationRouter({
    required this.navigatorKey,
    required this.apiClient,
    required this.auth,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final ApiClient apiClient;
  final AuthProvider auth;
  OverlayEntry? _banner;
  Timer? _bannerTimer;
  bool _opening = false;
  int _navigationGeneration = 0;

  void cancelPending() {
    _navigationGeneration++;
    _opening = false;
    dismissBanner();
  }

  Future<void> open(
    NotificationTarget target, {
    required bool Function() isCurrentSession,
  }) async {
    if (_opening || !auth.isAuthenticated || !isCurrentSession()) return;
    _opening = true;
    final generation = _navigationGeneration;
    try {
      final Widget screen;
      if (target.destination == NotificationDestination.claim) {
        final claim = await apiClient.getClaim(target.id);
        screen = ClaimDetailScreen(claim: claim);
      } else {
        final conversations = await apiClient.getConversations();
        final conversation = conversations
            .where((item) => item.id == target.id)
            .firstOrNull;
        screen = conversation == null
            ? const MainTabScreen(initialIndex: 2)
            : ChatScreen(
                conversationId: conversation.id,
                otherUser: conversation.otherUser,
                reportContext: conversation.reportContext,
                claimId: conversation.claimId,
                canSend: conversation.canSend,
                readonlyReason: conversation.readonlyReason,
              );
      }
      if (generation != _navigationGeneration ||
          !auth.isAuthenticated ||
          !isCurrentSession()) {
        return;
      }
      final navigator = navigatorKey.currentState;
      if (navigator == null || !navigator.mounted) return;
      if (screen is MainTabScreen) {
        unawaited(
          navigator.pushAndRemoveUntil<void>(
            MaterialPageRoute(builder: (_) => screen),
            (_) => false,
          ),
        );
      } else {
        unawaited(
          navigator.push<void>(MaterialPageRoute(builder: (_) => screen)),
        );
      }
    } catch (error) {
      if (generation != _navigationGeneration ||
          !auth.isAuthenticated ||
          !isCurrentSession()) {
        return;
      }
      final context = navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      final message = error is DioException && error.response?.statusCode == 404
          ? 'Notifikasi ini sudah tidak tersedia.'
          : apiErrorMessage(error);
      AppSnackBar.error(context, message);
    } finally {
      if (generation == _navigationGeneration) _opening = false;
    }
  }

  void showForeground({
    required NotificationTarget target,
    required String title,
    required String body,
    required bool Function() isCurrentSession,
  }) {
    if (!auth.isAuthenticated || !isCurrentSession()) return;
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    dismissBanner();
    late final OverlayEntry entry;
    bool dismissCurrentBanner() {
      if (!identical(_banner, entry)) return false;
      dismissBanner();
      return true;
    }

    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Dismissible(
              key: ObjectKey(entry),
              direction: DismissDirection.up,
              movementDuration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              resizeDuration: null,
              onDismissed: (_) => dismissCurrentBanner(),
              child: _ForegroundBanner(
                destination: target.destination,
                title: title,
                body: body,
                onClose: dismissCurrentBanner,
                onOpen: () {
                  if (dismissCurrentBanner()) {
                    unawaited(open(target, isCurrentSession: isCurrentSession));
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    _banner = entry;
    _bannerTimer = Timer(const Duration(seconds: 4), dismissCurrentBanner);
  }

  void dismissBanner() {
    final entry = _banner;
    _banner = null;
    _bannerTimer?.cancel();
    _bannerTimer = null;
    entry?.remove();
    entry?.dispose();
  }
}

class _ForegroundBanner extends StatelessWidget {
  const _ForegroundBanner({
    required this.destination,
    required this.title,
    required this.body,
    required this.onClose,
    required this.onOpen,
  });

  final NotificationDestination destination;
  final String title;
  final String body;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isChat = destination == NotificationDestination.chat;
    return Material(
      color: colors.surface,
      shadowColor: AppColors.scrim,
      elevation: 8,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isChat
                            ? colors.accentYellow.withValues(alpha: 0.22)
                            : colors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isChat
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.assignment_turned_in_outlined,
                        size: 22,
                        color: isChat ? colors.text : colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Tutup notifikasi',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              visualDensity: VisualDensity.standard,
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
