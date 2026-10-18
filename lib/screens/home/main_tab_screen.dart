import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../services/chat_service.dart';
import '../../services/fcm_service.dart';
import '../../utils/app_colors.dart';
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
      floatingActionButton: keyboardOpen
          ? null
          : FloatingActionButton(
              onPressed: () => showLaporSheet(context),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              shape: const CircleBorder(),
              child: const Icon(Icons.add),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: AppColors.surface,
        shape: const CircularNotchedRectangle(),
        notchMargin: 6,
        height: 64,
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            _NavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
              label: 'Beranda',
              active: _currentIndex == 0,
              onTap: () => _selectTab(0),
            ),
            _NavItem(
              icon: Icons.search_outlined,
              activeIcon: Icons.search,
              label: 'Cari',
              active: _currentIndex == 1,
              onTap: () => _selectTab(1),
            ),
            const SizedBox(width: 56), // ruang FAB tengah
            _NavItem(
              icon: Icons.chat_bubble_outline,
              activeIcon: Icons.chat_bubble,
              label: 'Chat',
              active: _currentIndex == 2,
              badge: _unreadChat,
              onTap: () => _selectTab(2),
            ),
            _NavItem(
              icon: Icons.person_outline,
              activeIcon: Icons.person,
              label: 'Profil',
              active: _currentIndex == 3,
              onTap: () => _selectTab(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.textSecondary;
    final iconWidget = Icon(active ? activeIcon : icon, color: color, size: 24);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              badge > 0
                  ? Badge.count(
                      count: badge,
                      backgroundColor: AppColors.accentYellow,
                      textColor: AppColors.primary,
                      child: iconWidget,
                    )
                  : iconWidget,
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}