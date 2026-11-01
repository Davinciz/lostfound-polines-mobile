import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../services/chat_service.dart';
import '../../services/fcm_service.dart';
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

class MainTabScreen extends StatefulWidget {
  const MainTabScreen({super.key});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  int _currentIndex = 0;

  final ApiClient _apiClient = ApiClient();
  final GlobalKey<ConversationListScreenState> _chatKey = GlobalKey();
  final GlobalKey<SearchScreenState> _searchKey = GlobalKey();

  int _unreadChat = 0;

  late final List<Widget> _screens = [
    HomeScreen(onOpenSearch: () => _selectTab(1)),
    SearchScreen(key: _searchKey),
    ConversationListScreen(
      key: _chatKey,
      onUnreadChanged: (n) {
        if (mounted && n != _unreadChat) setState(() => _unreadChat = n);
      },
    ),
    const ProfilScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initializeServices();
    _loadUnread();
  }

  Future<void> _initializeServices() async {
    // Initialize the shared Pusher client once for the session.
    await context.read<ChatService>().ensureInitialized();

    // Initialize FCM
    final fcmService = FcmService();
    await fcmService.initialize();

    // Get FCM token and send to server
    final token = await fcmService.getFcmToken();
    if (token != null) {
      await _apiClient.updateFcmToken(token);
    }
  }

  /// Total pesan belum dibaca untuk badge ikon Chat (Design.md §5.6).
  Future<void> _loadUnread() async {
    try {
      final conversations = await _apiClient.getConversations();
      final total = conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);
      if (mounted && total != _unreadChat) setState(() => _unreadChat = total);
    } catch (_) {
      // Badge tetap nilai terakhir; kegagalan jaringan tidak mengganggu nav.
    }
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    final leavingChat = _currentIndex == _chatTabIndex;
    final enteringChat = index == _chatTabIndex;
    setState(() => _currentIndex = index);
    if (enteringChat) _chatKey.currentState?.refresh();
    if (index == _searchTabIndex) _searchKey.currentState?.focusSearch();
    // Muat ulang badge saat masuk/keluar tab Chat.
    if (enteringChat || leavingChat) _loadUnread();
  }

  @override
  Widget build(BuildContext context) {
    // Keyboard terbuka → sembunyikan FAB agar tidak menutupi konten/input.
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: keyboardOpen
          ? null
          : AppBottomNav(
              selectedIndex: _currentIndex,
              unreadCount: _unreadChat,
              onSelect: _selectTab,
              onReport: () => openReportForm(context),
            ),
    );
  }
}
