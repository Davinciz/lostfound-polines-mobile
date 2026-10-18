import 'package:flutter/material.dart';

/// Halaman teks statis (kebijakan privasi, bantuan, tentang).
class InfoPageScreen extends StatelessWidget {
  final String title;
  final String body;

  const InfoPageScreen({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class PrivacyPolicyText {
  static const body = 'Kebijakan privasi belum tersedia. '
      'Aplikasi ini hanya menyimpan data akun Google yang kamu izinkan '
      '(nama, email, NIM, foto profil) dan data laporan yang kamu buat. '
      'Nomor WhatsApp hanya ditampilkan bila kamu mengaktifkannya.';
}

class TermsText {
  static const body = 'Syarat & ketentuan belum tersedia. '
      'Dengan menggunakan aplikasi ini, kamu setuju bahwa data laporan yang '
      'diisi benar dan dapat digunakan untuk proses pengembalian barang.';
}

class HelpText {
  static const body = 'Bantuan\n\n'
      '• Buat laporan Hilang bila kamu kehilangan barang.\n'
      '• Buat laporan Temuan bila kamu menemukan barang.\n'
      '• Ajukan Claim pada laporan temuan yang cocok dengan barangmu.\n'
      '• Hubungi penemu lewat tombol Chat atau WhatsApp di detail laporan.\n\n'
      'Jika masih terkendala, hubungi pengelola Lost & Found kampus.';
}

class AboutText {
  static const body = 'Campus Lost & Found\n\n'
      'Aplikasi pelaporan dan pengembalian barang hilang di lingkungan '
      'kampus.\n\n'
      'Versi 1.0.0';
}

/// Halaman Bantuan/FAQ (Design.md §5.17).
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const InfoPageScreen(title: 'Bantuan', body: HelpText.body);
  }
}

/// Halaman Tentang Aplikasi (Design.md §5.17).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const InfoPageScreen(title: 'Tentang Aplikasi', body: AboutText.body);
  }
}

