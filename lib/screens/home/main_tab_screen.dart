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
    with WidgetsBindingObserver, RouteAware {
  int _currentIndex = 0;

  final GlobalKey<ConversationListScreenState> _chatKey = GlobalKey();
  final GlobalKey<SearchScreenState> _searchKey = GlobalKey();
  ModalRoute<dynamic>? _subscribedRoute;

  late final List<Widget> _screens = [
    HomeScreen(onOpenSearch: () => _selectTab(1)),
    SearchScreen(key: _searchKey),
    ConversationListScreen(key: _chatKey),
    const ProfilScreen(),
  ];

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
    setState(() => _currentIndex = index);
    if (enteringChat) _chatKey.currentState?.refresh();
    if (index == _searchTabIndex) _searchKey.currentState?.focusSearch();
    // Muat ulang badge saat masuk/keluar tab Chat.
    if (enteringChat || leavingChat) _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    // Keyboard terbuka → sembunyikan FAB agar tidak menutupi konten/input.
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final unreadCount = context.watch<UnreadBadgeNotifier>().count;

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: keyboardOpen
          ? null
          : AppBottomNav(
              selectedIndex: _currentIndex,
              unreadCount: unreadCount,
              onSelect: _selectTab,
              onReport: () => openReportForm(context),
            ),
    );
  }
}
