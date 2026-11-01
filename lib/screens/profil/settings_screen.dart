import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/api_client.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import 'info_screens.dart';

/// Pengaturan (Design.md §5.19). Grup "Tampilan/Tema" sengaja dihilangkan
/// (light mode saja).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _pushKey = 'push_notifications_enabled';
  // TODO(ui-gap): false sampai FCM bisa dimatikan dari perangkat.
  static const _showPushToggle = false;

  bool _pushEnabled = true;
  bool _waVisible = false;
  bool _initialized = false;
  bool _isSavingWa = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final waVisible = context.read<AuthProvider>().user?.waVisible ?? false;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _pushEnabled = prefs.getBool(_pushKey) ?? true;
      _waVisible = waVisible;
      _initialized = true;
    });
  }

  Future<void> _setPush(bool value) async {
    setState(() => _pushEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pushKey, value);
    if (!mounted) return;
    AppSnackBar.info(context, 'Preferensi notifikasi push disimpan');
  }

  Future<void> _setWaVisible(bool value) async {
    final previous = _waVisible;
    setState(() {
      _waVisible = value;
      _isSavingWa = true;
    });
    try {
      final apiClient = context.read<ApiClient>();
      final authProvider = context.read<AuthProvider>();
      await apiClient.updateWaVisibility(value);
      final current = authProvider.user;
      if (current != null) {
        final updatedUser = current.copyWith(waVisible: value);
        await apiClient.saveCachedUser(updatedUser);
        authProvider.updateUser(updatedUser);
      }
      if (!mounted) return;
      setState(() => _isSavingWa = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _waVisible = previous;
        _isSavingWa = false;
      });
      AppSnackBar.error(context, 'Gagal menyimpan preferensi. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pushValue = _initialized ? _pushEnabled : true;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GroupCard(
            title: 'Notifikasi & Privasi',
            children: [
              if (_showPushToggle)
                SwitchListTile(
                  value: pushValue,
                  onChanged: _initialized ? _setPush : null,
                  title: const Text('Notifikasi push'),
                  subtitle: const Text('Simpan preferensi di perangkat'),
                ),
              if (_showPushToggle) const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Izin lokasi'),
                subtitle: const Text(
                  'Diatur lewat dialog saat memilih lokasi laporan',
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textSecondary,
                ),
                onTap: () => AppSnackBar.info(
                  context,
                  'Izin lokasi diminta saat kamu memilih titik lokasi laporan.',
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              SwitchListTile(
                value: _waVisible,
                onChanged:
                    _initialized && !_isSavingWa ? _setWaVisible : null,
                title: const Text('Tampilkan nomor WhatsApp'),
                subtitle: const Text(
                  'Nomor tampil di detail laporan yang kamu buat',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _GroupCard(
            title: 'Lainnya',
            children: [
              // 1. Kebijakan Privasi
              ListTile(
                title: const Text('Kebijakan privasi'),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textSecondary,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const InfoPageScreen(
                      title: 'Kebijakan Privasi',
                      content: Text(
                        PrivacyPolicyText.body,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              // 2. Syarat & Ketentuan
              ListTile(
                title: const Text('Syarat & ketentuan'),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textSecondary,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const InfoPageScreen(
                      title: 'Syarat & Ketentuan',
                      content: Text(
                        TermsText.body,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              const ListTile(
                title: Text('Versi aplikasi'),
                trailing: Text(
                  '1.0.0',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _GroupCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        Card(clipBehavior: Clip.antiAlias, child: Column(children: children)),
      ],
    );
  }
}