import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/chat_service.dart';
import '../../services/fcm_service.dart';
import '../../services/unread_badge_notifier.dart';
import '../../widgets/figcraft_components.dart';
import '../../utils/widgets.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import '../profil/profil_screen.dart';
import '../chat/conversation_list_screen.dart';

/// Index of the Chat tab (Design.md §5.6): Beranda, Cari, Chat, Profil —
/// tombol "+ Lapor" di tengah bukan halaman.
const int _chatTabIndex = 2;

/// Index of the Search tab.
const int _searchTabIndex = 1;

const int _profileTabIndex = 3;

final mainTabRouteObserver = _MainTabRouteObserver();

class _MainTabRouteObserver extends RouteObserver<ModalRoute<dynamic>> {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) return;
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) return;
    super.didRemove(route, previousRoute);
  }
}

class MainTabScreen extends StatefulWidget {
  final int initialIndex;

  const MainTabScreen({super.key, this.initialIndex = 0});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen>
    with WidgetsBindingObserver, RouteAware, SingleTickerProviderStateMixin {
  static const _tabDuration = Duration(milliseconds: 200);
  late final AnimationController _tabEntrance = AnimationController(
    vsync: this,
    duration: _tabDuration,
    value: 1,
  );
  int _currentIndex = 0;

  final GlobalKey<ConversationListScreenState> _chatKey = GlobalKey();
  final GlobalKey<SearchScreenState> _searchKey = GlobalKey();
  ModalRoute<dynamic>? _subscribedRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FcmService>().authenticatedScreenReady();
    });
    _initializeServices();
    _refreshUnread();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _subscribedRoute) return;
    if (_subscribedRoute != null) {
      mainTabRouteObserver.unsubscribe(this);
    }
    _subscribedRoute = route;
    if (route != null) mainTabRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    _tabEntrance.dispose();
    WidgetsBinding.instance.removeObserver(this);
    mainTabRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshUnread();
  }

  @override
  void didPopNext() => _refreshUnread();

  Future<void> _initializeServices() async {
    // Initialize the shared Pusher client once for the session.
    await context.read<ChatService>().ensureInitialized();
  }

  void _refreshUnread() {
    if (!mounted) return;
    unawaited(context.read<UnreadBadgeNotifier>().refresh());
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    final leavingChat = _currentIndex == _chatTabIndex;
    final enteringChat = index == _chatTabIndex;
    setState(() {
      _currentIndex = index;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _tabEntrance.value = 1;
    } else {
      _tabEntrance.forward(from: 0);
    }
    if (enteringChat) _chatKey.currentState?.refresh();
    if (index == _searchTabIndex) _searchKey.currentState?.focusSearch();
    // Muat ulang badge saat masuk/keluar tab Chat.
    if (enteringChat || leavingChat) _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    // Sembunyikan navigasi saat keyboard membuka area input Cari.
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final bottomClearance = keyboardOpen
        ? 0.0
        : MediaQuery.paddingOf(context).bottom +
              AppBottomNav.height +
              AppBottomNav.bottomGap +
              12;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final unreadCount = context.watch<UnreadBadgeNotifier>().count;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildTabs(disableAnimations, bottomClearance),
          if (!keyboardOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AppBottomNav(
                selectedIndex: _currentIndex,
                unreadCount: unreadCount,
                onSelect: _selectTab,
                onReport: () => openReportForm(context),
              ),
            ),
        ],
      ),
    );
  }

  // Keep the stack mounted while replaying the entrance on tab changes.
  Widget _buildTabs(bool disableAnimations, double bottomClearance) =>
      AnimatedBuilder(
        animation: _tabEntrance,
        builder: (context, child) {
          final progress = disableAnimations
              ? 1.0
              : Curves.easeOutCubic.transform(_tabEntrance.value);
          return Opacity(
            opacity: progress,
            child: Transform.translate(
              offset: Offset(0, 6 * (1 - progress)),
              child: child,
            ),
          );
        },
        child: IndexedStack(
          index: _currentIndex,
          children: [
            HeroMode(
              enabled: _currentIndex == 0,
              child: HomeScreen(
                onOpenSearch: () => _selectTab(_searchTabIndex),
                onOpenProfile: () => _selectTab(_profileTabIndex),
                bottomNavigationClearance: bottomClearance,
              ),
            ),
            HeroMode(
              enabled: _currentIndex == _searchTabIndex,
              child: SearchScreen(
                key: _searchKey,
                bottomNavigationClearance: bottomClearance,
              ),
            ),
            HeroMode(
              enabled: _currentIndex == _chatTabIndex,
              child: ConversationListScreen(
                key: _chatKey,
                bottomNavigationClearance: bottomClearance,
              ),
            ),
            HeroMode(
              enabled: _currentIndex == _profileTabIndex,
              child: ProfilScreen(
                isActive: _currentIndex == _profileTabIndex,
                bottomNavigationClearance: bottomClearance,
              ),
            ),
          ],
        ),
      );
}
