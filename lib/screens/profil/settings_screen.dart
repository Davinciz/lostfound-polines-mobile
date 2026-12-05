import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../services/theme_controller.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import 'info_screens.dart';

/// Pengaturan (Design.md §5.19) - Compact 1 Layar Pixel Perfect.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _waVisible;
  bool _locationPermission = true;
  bool _isSavingWa = false;

  static const _themeLabels = {
    ThemeMode.system: 'Sistem',
    ThemeMode.light: 'Terang',
    ThemeMode.dark: 'Gelap',
  };

  Future<void> _chooseTheme(ThemeController controller) async {
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Tema Aplikasi'),
        children: [
          RadioGroup<ThemeMode>(
            groupValue: controller.mode,
            onChanged: (mode) => Navigator.of(dialogContext).pop(mode),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in _themeLabels.entries)
                  RadioListTile<ThemeMode>(
                    value: entry.key,
                    title: Text(entry.value),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (mounted && selected != null) await controller.setMode(selected);
  }

  @override
  void initState() {
    super.initState();
    _waVisible = context.read<AuthProvider>().user?.waVisible ?? false;
  }

  Future<void> _setWaVisible(bool value) async {
    final previous = _waVisible;
    final authProvider = context.read<AuthProvider>();
    final sessionRevision = authProvider.sessionRevision;
    if (!authProvider.isSessionActive(sessionRevision)) return;
    setState(() {
      _waVisible = value;
      _isSavingWa = true;
    });
    try {
      final apiClient = context.read<ApiClient>();
      await apiClient.updateWaVisibility(value);
      if (!authProvider.isSessionActive(sessionRevision)) return;
      final current = authProvider.user;
      if (current != null) {
        final updatedUser = current.copyWith(waVisible: value);
        final saved = await authProvider.saveUserForSession(
          updatedUser,
          sessionRevision,
        );
        if (!saved || !authProvider.isSessionActive(sessionRevision)) return;
        authProvider.updateUser(updatedUser);
      }
      if (!mounted || !authProvider.isSessionActive(sessionRevision)) return;
      setState(() {
        _isSavingWa = false;
      });
    } catch (e) {
      if (!mounted || !authProvider.isSessionActive(sessionRevision)) return;
      setState(() {
        _waVisible = previous;
        _isSavingWa = false;
      });
      AppSnackBar.error(context, apiErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final themeController = context.watch<ThemeController>();
    final hasWhatsApp = (user?.whatsapp ?? '').trim().isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        titleSpacing: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Reveal(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionHeader(title: 'TAMPILAN'),
                    const SizedBox(height: 8),
                    _CardContainer(
                      children: [
                        _SettingsTile(
                          icon: Icons.palette_outlined,
                          title: 'Tema Aplikasi',
                          subtitle: 'Menyesuaikan tampilan sistem HP',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _themeLabels[themeController.mode]!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                                size: 20,
                              ),
                            ],
                          ),
                          onTap: () => _chooseTheme(themeController),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Reveal(
                delay: const Duration(milliseconds: 60),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionHeader(title: 'NOTIFIKASI & PRIVASI'),
                    const SizedBox(height: 8),
                    _CardContainer(
                      children: [
                        _SettingsTile(
                          icon: Icons.near_me_outlined,
                          title: 'Izin Lokasi',
                          subtitle: 'Bantu deteksi lokasi barang di area kampus Polines secara akurat',
                          trailing: Transform.scale(
                            scale: 0.85,
                            child: Switch(
                              value: _locationPermission,
                              activeThumbColor: AppColors.surface,
                              activeTrackColor: AppColors.primary,
                              inactiveThumbColor: AppColors.surface,
                              inactiveTrackColor: AppColors.disabled,
                              onChanged: (val) {
                                setState(() {
                                  _locationPermission = val;
                                });
                                AppSnackBar.info(
                                  context,
                                  'Izin lokasi diminta saat kamu memilih titik lokasi laporan.',
                                );
                              },
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 64,
                          endIndent: 16,
                          color: AppColors.border,
                        ),
                        _SettingsTile(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Tampilkan Nomor WhatsApp',
                          subtitle: 'Nomor tampil ke lawan klaim setelah klaim diterima.',
                          trailing: Transform.scale(
                            scale: 0.85,
                            child: Switch(
                              value: _waVisible,
                              activeThumbColor: AppColors.surface,
                              activeTrackColor: AppColors.primary,
                              inactiveThumbColor: AppColors.surface,
                              inactiveTrackColor: AppColors.disabled,
                              onChanged: _isSavingWa || !hasWhatsApp
                                  ? null
                                  : _setWaVisible,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Reveal(
                delay: const Duration(milliseconds: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionHeader(title: 'LAINNYA'),
                    const SizedBox(height: 8),
                    _CardContainer(
                      children: [
                        _SettingsTile(
                          icon: Icons.article_outlined,
                          title: 'Kebijakan Privasi',
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const InfoPageScreen(
                                title: 'Kebijakan Privasi',
                                content: PrivacyPolicyText(),
                              ),
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 64,
                          endIndent: 16,
                          color: AppColors.border,
                        ),
                        _SettingsTile(
                          icon: Icons.description_outlined,
                          title: 'Syarat & Ketentuan',
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const InfoPageScreen(
                                title: 'Syarat & Ketentuan',
                                content: TermsText(),
                              ),
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 64,
                          endIndent: 16,
                          color: AppColors.border,
                        ),
                        const _SettingsTile(
                          icon: Icons.info_outline_rounded,
                          title: 'Versi Aplikasi',
                          trailing: Text(
                            '1.0.0',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _CardContainer extends StatelessWidget {
  final List<Widget> children;
  const _CardContainer({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: children),
        ),
      ),
    );
  }
}

class _SettingsTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  State<_SettingsTile> createState() => _SettingsTileState();
}

class _SettingsTileState extends State<_SettingsTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tappable = widget.onTap != null;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final pressed = tappable && _pressed && !disableAnimations;
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 120);
    final tile = ListTile(
      onTap: widget.onTap,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: AppColors.bg,
          shape: BoxShape.circle,
        ),
        child: Icon(widget.icon, size: 19, color: AppColors.text),
      ),
      title: Text(
        widget.title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppColors.text,
        ),
      ),
      subtitle: widget.subtitle != null
          ? Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                widget.subtitle!,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
            )
          : null,
      trailing: tappable
          ? AnimatedSlide(
              offset: Offset(pressed ? 0.15 : 0, 0),
              duration: duration,
              curve: Curves.easeOutCubic,
              child: widget.trailing,
            )
          : widget.trailing,
    );
    if (!tappable) return tile;

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: pressed ? 0.985 : 1,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: tile,
      ),
    );
  }

  void _setPressed(bool pressed) {
    setState(() {
      _pressed = pressed;
    });
  }
}
