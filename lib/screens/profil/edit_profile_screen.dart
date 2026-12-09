import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme.dart';
import '../../utils/api_error.dart';
import '../../utils/widgets.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';

/// Edit Profil (Design.md §5.18).
///
/// WhatsApp dapat diperbarui lewat backend; field profil lain masih hanya-baca.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _waVisible = false;
  bool _initialized = false;
  bool _isSavingWa = false;
  final _whatsappController = TextEditingController();

  @override
  void dispose() {
    _whatsappController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final user = context.read<AuthProvider>().user;
    _waVisible = user?.waVisible ?? false;
    _whatsappController.text = user?.whatsapp ?? '';
    _initialized = true;
  }

  Future<void> _saveWhatsApp() async {
    final phoneNumber = _whatsappController.text.trim();
    final digitCount = phoneNumber.replaceAll(RegExp(r'\D'), '').length;
    if (phoneNumber.isNotEmpty && (digitCount < 8 || digitCount > 15)) {
      AppSnackBar.error(context, 'Nomor WhatsApp harus berisi 8–15 angka.');
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final sessionRevision = authProvider.sessionRevision;
    if (!authProvider.isSessionActive(sessionRevision)) return;
    setState(() {
      _isSavingWa = true;
    });
    try {
      final apiClient = context.read<ApiClient>();
      final updatedUser = await apiClient.updateWhatsApp(
        phoneNumber.isEmpty ? null : phoneNumber,
      );
      final saved = await authProvider.saveUserForSession(
        updatedUser,
        sessionRevision,
      );
      if (!saved || !authProvider.isSessionActive(sessionRevision)) return;
      authProvider.updateUser(updatedUser);
      if (!mounted || !authProvider.isSessionActive(sessionRevision)) return;
      setState(() {
        _whatsappController.text = updatedUser.whatsapp ?? '';
        _waVisible = updatedUser.waVisible;
        _isSavingWa = false;
      });
      AppSnackBar.success(context, 'Nomor WhatsApp berhasil disimpan.');
    } catch (e) {
      if (!mounted || !authProvider.isSessionActive(sessionRevision)) return;
      setState(() {
        _isSavingWa = false;
      });
      AppSnackBar.error(context, apiErrorMessage(e));
    }
  }

  Future<void> _toggleWaVisibility(bool value) async {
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
      AppSnackBar.success(
        context,
        value ? 'Nomor WhatsApp ditampilkan' : 'Nomor WhatsApp disembunyikan',
      );
    } catch (e) {
      if (!mounted || !authProvider.isSessionActive(sessionRevision)) return;
      setState(() {
        _waVisible = previous;
        _isSavingWa = false;
      });
      AppSnackBar.error(context, apiErrorMessage(e));
    }
  }

  AppBar _appBar(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AppBar(
      backgroundColor: colors.bg,
      foregroundColor: colors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text(
        'Edit Profil',
        style: textTheme.titleLarge?.copyWith(
          color: colors.text,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  /// Tombol primary ber-radius 12 dp; Gelap kuning + teks hitam.
  ButtonStyle _primaryButtonStyle(BuildContext context) {
    final colors = AppColors.of(context);
    return FilledButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final user = context.watch<AuthProvider>().user;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final hasSavedWhatsApp = (user?.whatsapp ?? '').trim().isNotEmpty;

    if (user == null) {
      return Scaffold(
        backgroundColor: colors.bg,
        appBar: _appBar(context),
        body: Center(
          child: Text(
            'Tidak ada data pengguna',
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: _appBar(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Reveal(
            child: Center(child: InitialsAvatar(name: user.name, size: 88)),
          ),
          const SizedBox(height: 24),
          Reveal(
            delay: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 60),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.surfaceDecoration(
                context,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // TODO(ui-gap): ubah foto profil menunggu endpoint update profil.
                  _ReadOnlyField(label: 'Nama Lengkap', value: user.name),
                  if ((user.nim ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _ReadOnlyField(label: 'NIM', value: user.nim),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _whatsappController,
                    enabled: !_isSavingWa,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp',
                      hintText: 'Contoh: 08xxxxxxxxxx',
                      helperText: 'Isi 8–15 angka. Kosongkan jika ingin menghapus nomor.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: _primaryButtonStyle(context),
                    onPressed: _isSavingWa ? null : _saveWhatsApp,
                    child: _isSavingWa
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              // Kontras di atas background disabled dua tema.
                              color: colors.neutral,
                            ),
                          )
                        : const Text('Simpan nomor WhatsApp'),
                  ),
                  const SizedBox(height: 12),
                  _ReadOnlyField(label: 'Email', value: user.email),
                  const SizedBox(height: 8),
                  Text(
                    'Email terikat akun Google SSO dan tidak dapat diubah.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Reveal(
            delay: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 120),
            child: AppSurface(
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _whatsappController,
                builder: (context, draft, _) => SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  value: _waVisible,
                  onChanged:
                      _isSavingWa ||
                          !hasSavedWhatsApp ||
                          draft.text.trim().isEmpty
                      ? null
                      : _toggleWaVisibility,
                  title: Text(
                    'Tampilkan nomor WhatsApp',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.text,
                    ),
                  ),
                  subtitle: Text(
                    'Nomor tampil ke lawan klaim setelah klaim diterima.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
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
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Nama, NIM, dan foto profil belum dapat diubah dari aplikasi.',
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Field hanya-baca dengan gaya input terkunci (bisa dibaca, tidak bisa diubah).
class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String? value;

  const _ReadOnlyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.labelMedium?.copyWith(
      color: colors.textSecondary,
    );
    return TextFormField(
      initialValue: (value ?? '').trim().isEmpty ? '-' : value!,
      readOnly: true,
      style: textTheme.bodyMedium?.copyWith(color: colors.text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: labelStyle,
        floatingLabelStyle: labelStyle,
        filled: true,
        fillColor: colors.neutralSoft,
      ),
    );
  }
}
