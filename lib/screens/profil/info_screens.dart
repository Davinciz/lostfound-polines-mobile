import 'package:flutter/material.dart';

/// Halaman teks statis generik (clean & minimalis)
class InfoPageScreen extends StatelessWidget {
  final String title;
  final Widget content;

  const InfoPageScreen({super.key, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF111111),
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: content,
      ),
    );
  }
}

/// Teks Statis Kebijakan Privasi
class PrivacyPolicyText {
  static const body = 'Kebijakan privasi belum tersedia. '
      'Aplikasi ini hanya menyimpan data akun Google yang kamu izinkan '
      '(nama, email, NIM, foto profil) dan data laporan yang kamu buat. '
      'Nomor WhatsApp hanya ditampilkan bila kamu mengaktifkannya.';
}

/// Teks Statis Syarat & Ketentuan
class TermsText {
  static const body = 'Syarat & ketentuan belum tersedia. '
      'Dengan menggunakan aplikasi ini, kamu setuju bahwa data laporan yang '
      'diisi benar dan dapat digunakan untuk proses pengembalian barang.';
}

/// Halaman Bantuan & FAQ (Layout Minimalis)
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return InfoPageScreen(
      title: 'Bantuan',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Panduan Penggunaan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111111),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 16),
          _buildMinimalCard(
            icon: Icons.search_rounded,
            title: 'Laporan Hilang',
            description: 'Buat laporan jika kamu kehilangan barang.',
          ),
          _buildMinimalCard(
            icon: Icons.back_hand_outlined,
            title: 'Laporan Temuan',
            description:
                'Laporkan barang yang kamu temukan agar dapat segera dikembalikan ke pemilik aslinya.',
          ),
          _buildMinimalCard(
            icon: Icons.verified_outlined,
            title: 'Ajukan Klaim',
            description:
                'Pilih tombol Claim pada laporan temuan yang memiliki kecocokan dengan barang milikmu.',
          ),
          _buildMinimalCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Kontak Pemilik / Penemu',
            description:
                'Hubungi penemu lewat tombol Chat atau WhatsApp di detail laporan.',
          ),
          const SizedBox(height: 24),

          // Banner Pengingat Kontak Pengelola
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFF5C400).withOpacity(0.5),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Color(0xFF111111), size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Masih ada kendala? Silakan hubungi pengelola Lost & Found.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF333333),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalCard({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF111111), size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Color(0xFF111111),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF666666),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Halaman Tentang Aplikasi (Layout Minimalis)
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return InfoPageScreen(
      title: 'Tentang Aplikasi',
      content: Center(
        child: Column(
          children: [
            const SizedBox(height: 32),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.search_rounded,
                size: 36,
                color: Color(0xFFF5C400),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Campus Lost & Found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF111111),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Versi 1.0.0',
              style: TextStyle(fontSize: 13, color: Color(0xFF888888)),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: const Text(
                'Aplikasi pelaporan dan pengembalian barang hilang di lingkungan kampus. Dirancang untuk membantu civitas akademika menemukan atau mengembalikan barang secara cepat dan transparan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF555555),
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}