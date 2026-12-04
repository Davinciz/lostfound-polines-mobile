import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../widgets/figcraft_components.dart';

/// Halaman teks statis generik (clean & minimalis)
class InfoPageScreen extends StatelessWidget {
  final String title;
  final Widget content;

  const InfoPageScreen({super.key, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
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
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.onPrimary,
          ),
        ),
        backgroundColor: AppColors.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.onPrimary),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: content,
      ),
    );
  }
}

/// Teks Statis Kebijakan Privasi
class PrivacyPolicyText extends StatelessWidget {
  const PrivacyPolicyText({super.key});

  static const body =
      'Kebijakan privasi belum tersedia. '
      'Aplikasi ini hanya menyimpan data akun Google yang kamu izinkan '
      '(nama, email, NIM, foto profil) dan data laporan yang kamu buat. '
      'Nomor WhatsApp hanya ditampilkan bila kamu mengaktifkannya.';

  @override
  Widget build(BuildContext context) {
    return Reveal(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.shield_outlined, color: AppColors.primary, size: 22),
                SizedBox(width: 10),
                Text(
                  'Perlindungan Data & Privasi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 14),
            const Text(
              body,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Teks Statis Syarat & Ketentuan
class TermsText extends StatelessWidget {
  const TermsText({super.key});

  static const body =
      'Syarat & ketentuan belum tersedia. '
      'Dengan menggunakan aplikasi ini, kamu setuju bahwa data laporan yang '
      'diisi benar dan dapat digunakan untuk proses pengembalian barang.';

  @override
  Widget build(BuildContext context) {
    return Reveal(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.gavel_outlined, color: AppColors.primary, size: 22),
                SizedBox(width: 10),
                Text(
                  'Ketentuan Penggunaan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 14),
            const Text(
              body,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Halaman Bantuan & FAQ
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return InfoPageScreen(
      title: 'Bantuan & FAQ',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Reveal(
            child: Padding(
              padding: EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                'Bantuan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.text,
                ),
              ),
            ),
          ),
          Reveal(
            delay: const Duration(milliseconds: 40),
            child: _buildMinimalCard(
              icon: Icons.search_rounded,
              title: 'Laporan Hilang',
              description: 'Buat laporan jika kamu kehilangan barang.',
            ),
          ),
          Reveal(
            delay: const Duration(milliseconds: 80),
            child: _buildMinimalCard(
              icon: Icons.front_hand_outlined,
              title: 'Laporan Temuan',
              description: 'Laporkan barang yang kamu temukan agar dapat segera dikembalikan ke pemilik aslinya.',
            ),
          ),
          Reveal(
            delay: const Duration(milliseconds: 120),
            child: _buildMinimalCard(
              icon: Icons.verified_outlined,
              title: 'Ajukan Klaim',
              description: 'Pilih tombol Claim pada laporan temuan yang memiliki kecocokan dengan barang milikmu.',
            ),
          ),
          Reveal(
            delay: const Duration(milliseconds: 160),
            child: _buildMinimalCard(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Kontak Pemilik / Penemu',
              description: 'Hubungi penemu lewat tombol Chat atau WhatsApp di detail laporan.',
            ),
          ),
          const SizedBox(height: 12),
          Reveal(
            delay: const Duration(milliseconds: 200),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primarySoft.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.accentYellow.withValues(alpha: 0.8),
                  width: 1.2,
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.text,
                    size: 20,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Masih ada kendala? Silakan hubungi pengelola aplikasi Lost & Found.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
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
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, color: AppColors.text, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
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

/// Halaman Tentang Aplikasi
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return InfoPageScreen(
      title: 'Tentang Aplikasi',
      content: Center(
        child: Column(
          children: [
            const SizedBox(height: 24),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.75, end: 1),
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) => Transform.scale(
                scale: disableAnimations ? 1 : scale,
                child: child,
              ),
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.search_rounded,
                  size: 36,
                  color: AppColors.accentYellow,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Reveal(
              delay: Duration(milliseconds: 60),
              child: Column(
                children: [
                  Text(
                    'Campus Lost & Found',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Versi 1.0.0',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Reveal(
              delay: const Duration(milliseconds: 120),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'Aplikasi pelaporan dan pengembalian barang hilang di lingkungan kampus. Dirancang untuk membantu warga kampus menemukan atau mengembalikan barang secara cepat dan transparan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
