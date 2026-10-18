import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../utils/app_colors.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_screen.dart';
import '../../services/chat_service.dart';
import '../../services/google_sign_in_service.dart';
import 'my_reports_screen.dart';
import '../claim/my_claims_screen.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  final ApiClient _apiClient = ApiClient();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              // Settings
            },
          ),
        ],
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.user;

          if (user == null) {
            return const Center(
              child: Text('Tidak ada data pengguna'),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Profile Header
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                          child: user.profileImageUrl != null
                              ? Image.network(
                                  user.profileImageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(
                                      Icons.person,
                                      size: 48,
                                      color: AppColors.primary,
                                    );
                                  },
                                )
                              : const Icon(
                                  Icons.person,
                                  size: 48,
                                  color: AppColors.primary,
                                ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          user.name ?? 'Pengguna',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        if (user.nim != null)
                          Text(
                            'NIM: ${user.nim}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                          ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: user.isAdmin
                                ? AppColors.rejected.withValues(alpha: 0.1)
                                : AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            user.isAdmin ? 'Admin' : 'User',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: user.isAdmin ? AppColors.rejected : AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // Profile Options
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Edit Profil'),
                  subtitle: const Text('Ubah nama, foto, atau informasi profil'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.visibility_outlined),
                  title: const Text('Visibilitas WhatsApp'),
                  subtitle: Text(
                    user.waVisible ? 'Nomor WhatsApp ditampilkan' : 'Nomor WhatsApp disembunyikan',
                  ),
                  trailing: Switch(
                    value: user.waVisible,
                    onChanged: (value) async {
                      await _apiClient.updateWaVisibility(value);
                      if (mounted) {
                        // Reload user data
                        final updatedUser = await _apiClient.getCachedUser();
                        if (updatedUser != null) {
                          authProvider.updateUser(updatedUser);
                        }
                      }
                    },
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Riwayat Laporan'),
                  subtitle: const Text('Lihat laporan yang pernah dibuat'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyReportsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.assignment_outlined),
                  title: const Text('Claim Saya'),
                  subtitle: const Text('Lihat claim yang kamu ajukan'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyClaimsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifikasi'),
                  subtitle: const Text('Kelola preferensi notifikasi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.rejected),
                  title: const Text('Keluar'),
                  subtitle: const Text('Keluar dari akun ini'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Keluar'),
                        content: const Text('Yakin ingin keluar dari aplikasi?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Batal'),
                          ),
                          ElevatedButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
                              final googleService = GoogleSignInService(serverClientId);
                              // Drop Pusher subscriptions before the token is cleared.
                              await context.read<ChatService>().disconnect();
                              await authProvider.logoutWithGoogle(googleService);
                              if (context.mounted) {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const AuthScreen(),
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.rejected,
                            ),
                            child: const Text('Keluar'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
