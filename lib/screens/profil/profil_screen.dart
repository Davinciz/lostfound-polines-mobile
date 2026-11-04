import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_screen.dart';
import '../../services/chat_service.dart';
import '../../services/google_sign_in_service.dart';
import 'my_reports_screen.dart';
import '../claim/my_claims_screen.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import 'notification_screen.dart';
import 'info_screens.dart';

/// Profil (Design.md §5.17).
class ProfilScreen extends StatelessWidget {
  const ProfilScreen({super.key});

  Future<void> _logout(BuildContext context, AuthProvider authProvider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin ingin keluar dari aplikasi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    final chatService = context.read<ChatService>();
    Future<void> logout;
    try {
      logout = authProvider.logoutWithGoogle(
        GoogleSignInService(serverClientId),
      );
    } catch (_) {
      logout = authProvider.logout();
    }
    // Start FCM shutdown immediately; Pusher teardown cannot delay its guard.
    await Future.wait([logout, chatService.disconnect().catchError((_) {})]);
    if (context.mounted && !authProvider.isAuthenticated) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const AuthScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.user;

          if (user == null) {
            return const Center(child: Text('Tidak ada data pengguna'));
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Profil',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 24),
                  Center(child: InitialsAvatar(name: user.name, size: 88)),
                  const SizedBox(height: 12),
                  Text(
                    (user.name ?? 'Pengguna').trim(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if ((user.email ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      user.email!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                  if ((user.nim ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'NIM ${user.nim}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EditProfileScreen(),
                      ),
                    ),
                    child: const Text('Edit Profil'),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _MenuTile(
                          icon: Icons.assignment_outlined,
                          label: 'Laporan Saya',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MyReportsScreen(),
                            ),
                          ),
                        ),
                        const Divider(indent: 56),
                        _MenuTile(
                          icon: Icons.handshake_outlined,
                          label: 'Claim Saya',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MyClaimsScreen(),
                            ),
                          ),
                        ),
                        const Divider(indent: 56),
                        _MenuTile(
                          icon: Icons.notifications_outlined,
                          label: 'Notifikasi',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const NotificationScreen(),
                            ),
                          ),
                        ),
                        const Divider(indent: 56),
                        _MenuTile(
                          icon: Icons.settings_outlined,
                          label: 'Pengaturan',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                        ),
                        const Divider(indent: 56),
                        _MenuTile(
                          icon: Icons.help_outline,
                          label: 'Bantuan',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const HelpScreen(),
                            ),
                          ),
                        ),
                        const Divider(indent: 56),
                        _MenuTile(
                          icon: Icons.info_outline,
                          label: 'Tentang Aplikasi',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AboutScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextButton.icon(
                    onPressed: () => _logout(context, authProvider),
                    icon: const Icon(Icons.logout, color: AppColors.danger),
                    label: const Text(
                      'Keluar',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        ),
        child: Icon(icon, size: 18, color: AppColors.primary),
      ),
      title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
    );
  }
}
