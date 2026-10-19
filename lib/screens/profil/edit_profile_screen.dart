import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';

/// Edit Profil (Design.md §5.18).
///
/// Backend hanya menyediakan `PUT /users/me/wa-visibility`; field lain
/// ditampilkan hanya-baca (tidak ada tombol Simpan palsu).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _waVisible = false;
  bool _initialized = false;
  bool _isSavingWa = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _waVisible = context.read<AuthProvider>().user?.waVisible ?? false;
    _initialized = true;
  }

  Future<void> _toggleWaVisibility(bool value) async {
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
      AppSnackBar.success(
        context,
        value ? 'Nomor WhatsApp ditampilkan' : 'Nomor WhatsApp disembunyikan',
      );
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
    final user = context.watch<AuthProvider>().user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Profil')),
        body: const Center(child: Text('Tidak ada data pengguna')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: InitialsAvatar(name: user.name, size: 88)),
          const SizedBox(height: 24),
          // TODO(ui-gap): ubah foto profil menunggu endpoint update profil.
          _ReadOnlyField(label: 'Nama Lengkap', value: user.name),
          if ((user.nim ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            _ReadOnlyField(label: 'NIM', value: user.nim),
          ],
          const SizedBox(height: 12),
          _ReadOnlyField(label: 'No. WhatsApp', value: user.whatsapp),
          const SizedBox(height: 12),
          _ReadOnlyField(label: 'Email', value: user.email),
          const SizedBox(height: 8),
          const Text(
            'Email terikat akun Google SSO dan tidak dapat diubah.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              value: _waVisible,
              onChanged: _isSavingWa ? null : _toggleWaVisibility,
              title: const Text('Tampilkan nomor WhatsApp'),
              subtitle: const Text(
                'Nomor WhatsApp hanya terlihat oleh pengguna yang membuka '
                'detail laporanmu.',
              ),
              secondary: _isSavingWa
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            // TODO(ui-gap): tombol simpan + ubah nama/foto menunggu endpoint
            // update profil (saat ini hanya visibilitas WhatsApp yang bisa diubah).
            'Nama, NIM, nomor WhatsApp, dan foto profil belum dapat diubah '
            'dari aplikasi.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Field hanya-baca dengan gaya input disabled.
class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String? value;

  const _ReadOnlyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: (value ?? '').trim().isEmpty ? '-' : value!,
      readOnly: true,
      enabled: false,
      decoration: InputDecoration(labelText: label),
    );
  }
}
