import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../services/chat_service.dart';
import '../../services/fcm_service.dart';
import '../../utils/app_colors.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import '../profil/profil_screen.dart';
import '../chat/conversation_list_screen.dart';

/// Index of the Chat tab, used to refresh the list on selection.
const int _chatTabIndex = 3;

class MainTabScreen extends StatefulWidget {
  const MainTabScreen({super.key});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  int _currentIndex = 0;

  final GlobalKey<ConversationListScreenState> _chatKey = GlobalKey();

  late final List<Widget> _screens = [
    const HomeScreen(),
    const SearchScreen(),
    Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_circle_outline,
            size: 64,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 16),
          const Text(
            'Lapor',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () {
                  // Navigate to lost report form
                },
                child: const Text('Barang Hilang'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  // Navigate to found report form
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                ),
                child: const Text('Barang Ditemukan'),
              ),
            ],
          ),
        ],
      ),
    ),
    ConversationListScreen(key: _chatKey),
    const ProfilScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initializeServices();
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
      final apiClient = ApiClient();
      await apiClient.updateFcmToken(token);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          final enteringChat =
              index == _chatTabIndex && _currentIndex != _chatTabIndex;
          setState(() {
            _currentIndex = index;
          });
          // IndexedStack keeps the list alive; refresh on entering the tab.
          if (enteringChat) {
            _chatKey.currentState?.refresh();
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.search),
            label: 'Cari',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            activeIcon: Icon(Icons.add_circle),
            label: 'Lapor',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            activeIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
