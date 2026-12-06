import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_screen.dart';
import '../../services/chat_service.dart';
import '../../services/google_sign_in_service.dart';
import 'my_reports_screen.dart';
import '../claim/my_claims_screen.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import 'info_screens.dart';

/// Profil Screen Compact (1 layar tanpa scroll berlebih).
class ProfilScreen extends StatelessWidget {
  final bool isActive;
  final double bottomNavigationClearance;

  const ProfilScreen({
    super.key,
    this.isActive = true,
    this.bottomNavigationClearance = 0,
  });

  Future<void> _logout(BuildContext context, AuthProvider authProvider) async {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Keluar',
          style: textTheme.titleLarge?.copyWith(color: colors.text),
        ),
        content: Text(
          'Yakin ingin keluar dari aplikasi?',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: colors.textSecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              // Kontras aman di dua tema: merah + teks gelap saat Gelap,
              // merah + teks putih saat Terang.
              backgroundColor: colors.danger,
              foregroundColor: dark ? colors.bg : colors.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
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
    await Future.wait([logout, chatService.disconnect().catchError((_) {})]);
    if (context.mounted && !authProvider.isAuthenticated) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const AuthScreen()));
    }
  }

  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Tombol aksi ber-radius 12 dp dengan kontras teks dari palet aktif.
  ButtonStyle _actionButtonStyle(
    BuildContext context, {
    required Color foreground,
    required Color border,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: foreground,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      side: BorderSide(color: border, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.of(context).bg,
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.user;

          if (user == null) {
            return const Center(child: Text('Tidak ada data pengguna'));
          }

          final initials = _getInitials(user.name);

          return SafeArea(
            bottom: bottomNavigationClearance == 0,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                bottomNavigationClearance == 0 ? 12 : bottomNavigationClearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Profil',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.of(context).text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Reveal(
                    enabled: isActive,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: CircleAvatar(
                            radius: 42,
                            backgroundColor: AppColors.of(context).primary,
                            child: Text(
                              initials,
                              style: TextStyle(
                                color: AppColors.of(context).onPrimary,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          (user.name ?? 'Pengguna').trim(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.of(context).text,
                          ),
                        ),
                        if ((user.email ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            user.email!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.of(context).textSecondary,
                            ),
                          ),
                        ],
                        if ((user.nim ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'NIM: ${user.nim}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.of(context).textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Center(
                          child: SizedBox(
                            height: 36,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const EditProfileScreen(),
                                ),
                              ),
                              icon: Icon(
                                Icons.tune_rounded,
                                size: 16,
                                color: AppColors.of(context).text,
                              ),
                              label: Text(
                                'Edit Profil',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.of(context).text,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: AppColors.of(context).text,
                                  width: 1.1,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    enabled: isActive,
                    delay: const Duration(milliseconds: 60),
                    child: Container(
                      decoration: AppTheme.surfaceDecoration(
                        context,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _MenuTile(
                              icon: Icons.folder_outlined,
                              title: 'Laporan Saya',
                              subtitle:
                                  'Barang hilang & temuan yang kamu laporkan',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MyReportsScreen(),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 64,
                              endIndent: 16,
                              color: AppColors.of(context).border,
                            ),
                            _MenuTile(
                              icon: Icons.verified_user_outlined,
                              title: 'Claim Saya',
                              subtitle: 'Pantau proses klaim barangmu',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MyClaimsScreen(),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 64,
                              endIndent: 16,
                              color: AppColors.of(context).border,
                            ),
                            _MenuTile(
                              icon: Icons.settings_outlined,
                              title: 'Pengaturan',
                              subtitle: 'Tema, notifikasi, dan preferensi akun',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SettingsScreen(),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 64,
                              endIndent: 16,
                              color: AppColors.of(context).border,
                            ),
                            _MenuTile(
                              icon: Icons.help_outline_rounded,
                              title: 'Bantuan',
                              subtitle: 'Pusat bantuan & FAQ kampus',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const HelpScreen(),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 64,
                              endIndent: 16,
                              color: AppColors.of(context).border,
                            ),
                            _MenuTile(
                              icon: Icons.info_outline_rounded,
                              title: 'Tentang Aplikasi',
                              subtitle: 'Versi 1.0.0 · Lost & Found Polines',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AboutScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    enabled: isActive,
                    delay: const Duration(milliseconds: 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: InkWell(
                            onTap: () => _logout(context, authProvider),
                            borderRadius: BorderRadius.circular(
                              AppTheme.buttonRadius,
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.logout_rounded,
                                    color: AppColors.of(context).danger,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Keluar',
                                    style: TextStyle(
                                      color: AppColors.of(context).danger,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Polines Lost & Found v1.0.0\nUPT Komputer & Kemahasiswaan Politeknik Negeri Semarang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.of(context).textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ],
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

class _MenuTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 120);
    final pressed = _pressed && !disableAnimations;
    return AnimatedScale(
      scale: pressed ? 0.985 : 1,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (value) {
          setState(() {
            _pressed = value;
          });
        },
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 0,
          ),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.of(context).bg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.icon,
              size: 18,
              color: AppColors.of(context).text,
            ),
          ),
          title: Text(
            widget.title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.of(context).text,
            ),
          ),
          subtitle: Text(
            widget.subtitle,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.of(context).textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: AnimatedSlide(
            offset: Offset(pressed ? 0.15 : 0, 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            child: Icon(
              Icons.chevron_right_rounded,
              color: AppColors.of(context).textSecondary,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}
