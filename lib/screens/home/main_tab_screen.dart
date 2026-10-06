import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../models/lost_report.dart';
import '../../models/found_report.dart';
import '../../models/claim.dart';
import '../../services/camera_service.dart';
import '../../services/location_service.dart';
import '../../services/fcm_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import '../laporan/lost_report_form_screen.dart';
import '../laporan/found_report_form_screen.dart';
import '../laporan/lost_report_detail_screen.dart';
import '../laporan/found_report_detail_screen.dart';
import '../claim/claim_screen.dart';
import '../profil/profil_screen.dart';

class MainTabScreen extends StatefulWidget {
  const MainTabScreen({super.key});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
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
    const ProfilScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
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
          setState(() {
            _currentIndex = index;
          });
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
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
