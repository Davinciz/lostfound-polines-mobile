import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/display_name.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_screen.dart';
import '../../services/google_sign_in_service.dart';
import 'my_reports_screen.dart';
import '../claim/my_claims_screen.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import 'info_screens.dart';

/// Profil Screen Compact (1 layar tanpa scroll berlebih).
class ProfilScreen extends StatefulWidget {
  final bool isActive;
  final double bottomNavigationClearance;

  const ProfilScreen({
    super.key,
    this.isActive = true,
    this.bottomNavigationClearance = 0,
  });

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _logoutPending = false;

  Future<void> _confirmLogout(AuthProvider authProvider) async {
    if (_logoutPending || authProvider.isLoggingOut) return;
    setState(() {
      _logoutPending = true;
    });
    try {
      await _logout(authProvider);
    } finally {
      if (mounted) {
        setState(() {
          _logoutPending = false;
        });
      }
    }
  }

  Future<void> _logout(AuthProvider authProvider) async {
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
    if (confirmed != true || !mounted || authProvider.isLoggingOut) return;

    const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    Future<void> logout;
    try {
      logout = authProvider.logoutWithGoogle(
        context.read<GoogleSignInService?>() ??
            GoogleSignInService(serverClientId),
      );
    } catch (_) {
      logout = authProvider.logout();
    }
    await logout;
    if (mounted && !authProvider.isAuthenticated) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
        (_) => false,
      );
    }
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
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: colors.bg,
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.user;
          final actionsDisabled = _logoutPending || authProvider.isLoggingOut;

          if (user == null) {
            return Center(
              child: Text(
                'Tidak ada data pengguna',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            );
          }

          final initials = displayInitials(user.name);
          final email = user.email ?? '';
          final nim = user.nim ?? '';

          return SafeArea(
            bottom: widget.bottomNavigationClearance == 0,
            child: SingleChildScrollView(
              // Clearance nav + 8 dp supaya tombol "Keluar" dan footer tetap
              // terlihat penuh di atas Floating Bottom Nav Bar.
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                widget.bottomNavigationClearance == 0
                    ? 16
                    : widget.bottomNavigationClearance + 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Profil',
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Reveal(
                    enabled: widget.isActive,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: AppTheme.surfaceDecoration(
                        context,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: CircleAvatar(
                              radius: 40,
                              backgroundColor: colors.primary,
                              child: Text(
                                initials,
                                style: textTheme.headlineSmall?.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            (user.name ?? 'Pengguna').trim(),
                            textAlign: TextAlign.center,
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.text,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              email,
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                          if (nim.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'NIM: $nim',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: actionsDisabled
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const EditProfileScreen(),
                                      ),
                                    ),
                              icon: const Icon(Icons.tune_rounded, size: 16),
                              label: const Text('Edit Profil'),
                              style: _actionButtonStyle(
                                context,
                                foreground: colors.text,
                                border: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    enabled: widget.isActive,
                    delay: const Duration(milliseconds: 60),
                    child: AppSurface(
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _MenuTile(
                            icon: Icons.folder_outlined,
                            title: 'Laporan Saya',
                            subtitle:
                                'Barang hilang & temuan yang kamu laporkan',
                            onTap: actionsDisabled
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const MyReportsScreen(),
                                    ),
                                  ),
                          ),
                          const Divider(height: 1, indent: 72, endIndent: 16),
                          _MenuTile(
                            icon: Icons.verified_user_outlined,
                            title: 'Claim Saya',
                            subtitle: 'Pantau proses klaim barangmu',
                            onTap: actionsDisabled
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const MyClaimsScreen(),
                                    ),
                                  ),
                          ),
                          const Divider(height: 1, indent: 72, endIndent: 16),
                          _MenuTile(
                            icon: Icons.settings_outlined,
                            title: 'Pengaturan',
                            subtitle: 'Tema, notifikasi, dan preferensi akun',
                            onTap: actionsDisabled
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const SettingsScreen(),
                                    ),
                                  ),
                          ),
                          const Divider(height: 1, indent: 72, endIndent: 16),
                          _MenuTile(
                            icon: Icons.help_outline_rounded,
                            title: 'Bantuan',
                            subtitle: 'Pusat bantuan & FAQ kampus',
                            onTap: actionsDisabled
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const HelpScreen(),
                                    ),
                                  ),
                          ),
                          const Divider(height: 1, indent: 72, endIndent: 16),
                          _MenuTile(
                            icon: Icons.info_outline_rounded,
                            title: 'Tentang Aplikasi',
                            subtitle: 'Versi 1.0.0 · Lost&Found',
                            onTap: actionsDisabled
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const AboutScreen(),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    enabled: widget.isActive,
                    delay: const Duration(milliseconds: 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: OutlinedButton.icon(
                            onPressed: actionsDisabled
                                ? null
                                : () => _confirmLogout(authProvider),
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Keluar'),
                            style: _actionButtonStyle(
                              context,
                              foreground: colors.danger,
                              border: colors.danger,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Lost&Found v1.0.0\nUPT Komputer & Kemahasiswaan Politeknik Negeri Semarang',
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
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
  final VoidCallback? onTap;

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
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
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
          enabled: widget.onTap != null,
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.neutralSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(widget.icon, size: 20, color: colors.text),
          ),
          title: Text(
            widget.title,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.text,
            ),
          ),
          subtitle: Text(
            widget.subtitle,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: AnimatedSlide(
            offset: Offset(pressed ? 0.15 : 0, 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            child: Icon(
              Icons.chevron_right_rounded,
              color: colors.textSecondary,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}
