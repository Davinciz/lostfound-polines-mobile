import 'package:flutter/material.dart';

/// Design tokens — palet hitam-kuning (Design.md §2.1, light mode).
///
/// Nilai lama yang masih dipakai di kode dipertahankan sebagai alias ke token
/// baru supaya tidak ada pemakaian yang putus; pemakaian baru sebaiknya memakai
/// nama token di bawah.
class AppColors {
  // Brand / aksi utama
  static const Color primary = Color(0xFF111111); // hitam
  static const Color primaryDark = Color(0xFF000000);
  static const Color primarySoft = Color(0xFFFFF3B0);
  static const Color accentYellow = Color(0xFFF5C400);

  static const Color navInactive = Color(0xFF4A443A);
  static const Color photoPlaceholder = Color(0xFFE9E1D0);
  static const Color labelLost = Color(0xFFB4472F);
  // Present in FigCraft; final approval of this token is pending.
  static const Color textOnInk = Color(0xFFCFCABF);

  // Status semantik
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFEAF7EE);
  static const Color warning = Color(0xFFC2560A);
  static const Color warningSoft = Color(0xFFFFF1E6);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color neutral = Color(0xFF475467);
  static const Color neutralSoft = Color(0xFFEEF0F3);

  // Dasar
  static const Color bg = Color(0xFFF6F1E7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color text = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF5A5347);
  static const Color border = Color(0xFFE5E5E5);
  static const Color disabled = Color(0xFFD9D9D9);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color scrim = Color(0x73000000);

  // ---- Alias untuk kompatibilitas kode lama ----
  static const Color primaryLight = accentYellow;
  static const Color returned = success;
  static const Color pending = warning;
  static const Color claimed = primary;
  static const Color rejected = danger;
  static const Color withdrawn = neutral;
  static const Color textPrimary = text;
  static const Color textLight = textSecondary;
  static const Color background = bg;
  static const Color cardBackground = surface;

  /// Kategori tidak punya warna di Design.md (§2.5); chip kategori netral.
  static const Map<String, Color> categoryColors = {
    'buku': neutral,
    'elektronik': neutral,
    'jaket_kemeja': neutral,
    'dompet': neutral,
    'aksesoris': neutral,
    'alat_tulis': neutral,
    'lainnya': neutral,
  };

  // Category labels
  static const Map<String, String> categoryLabels = {
    'buku': 'Buku',
    'elektronik': 'Elektronik',
    'jaket_kemeja': 'Jaket/Kemeja',
    'dompet': 'Dompet',
    'aksesoris': 'Aksesoris',
    'alat_tulis': 'Alat Tulis',
    'lainnya': 'Lainnya',
  };

  /// Label status laporan (Design.md §2.4).
  static const Map<String, String> reportStatusLabels = {
    'pending': 'Pending',
    'claimed': 'Claimed',
    'returned': 'Returned',
    'closed': 'Closed',
  };

  /// Label status claim (Design.md §2.4).
  static const Map<String, String> claimStatusLabels = {
    'pending': 'Menunggu',
    'accepted': 'Diterima',
    'returned': 'Diserahkan',
    'rejected': 'Ditolak',
    'withdrawn': 'Dibatalkan',
  };
}
