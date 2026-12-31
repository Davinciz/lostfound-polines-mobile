import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';

/// Notifikasi (Design.md §5.16).
///
/// Backend belum punya endpoint/tabel notifikasi, jadi layar ini hanya
/// menampilkan empty state — tidak ada data palsu.
class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          TextButton(
            // TODO(ui-gap): "Tandai semua dibaca" menunggu endpoint notifikasi.
            onPressed: null,
            child: const Text('Tandai semua dibaca'),
          ),
        ],
      ),
      // TODO(ui-gap): list notifikasi (claim/chat/update laporan) menunggu
      // endpoint & tabel notifikasi di backend.
      body: const EmptyState(
        icon: Icons.notifications_none,
        title: 'Belum ada notifikasi',
        message:
            'Pemberitahuan tentang claim, chat, dan update laporan akan tampil '
            'di sini.',
      ),
      backgroundColor: AppColors.of(context).bg,
    );
  }
}
