import 'package:flutter/material.dart';

class AppColors {
  // Primary colors from Design.md (hitam-kuning)
  static const Color primary = Color(0xFF111111);
  static const Color primaryDark = Color(0xFF000000);
  static const Color primaryLight = Color(0xFFFFF3B0);
  static const Color accentYellow = Color(0xFFF5C400);
  
  // Status colors
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFEAF7EE);
  static const Color warning = Color(0xFFC2560A);
  static const Color warningSoft = Color(0xFFFFF1E6);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color neutral = Color(0xFF475467);
  static const Color neutralSoft = Color(0xFFEEF0F3);

  // Backward compatibility
  static const Color returned = success;
  static const Color pending = warning;
  static const Color claimed = primary;
  static const Color rejected = danger;
  static const Color withdrawn = neutral;

  // Text colors
  static const Color text = Color(0xFF0D0D0D);
  static const Color textPrimary = Color(0xFF0D0D0D);
  static const Color textSecondary = Color(0xFF5C5C5C);
  static const Color textLight = Color(0xFF9CA3AF);

  // Background
  static const Color bg = Color(0xFFFAFAFA);
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE5E5E5);

  // Category colors
  static const Map<String, Color> categoryColors = {
    'buku': Color(0xFF3B82F6),
    'elektronik': Color(0xFF8B5CF6),
    'jaket_kemeja': Color(0xFFEC4899),
    'dompet': Color(0xFFF59E0B),
    'aksesoris': Color(0xFF10B981),
    'alat_tulis': Color(0xFF6B7280),
    'lainnya': Color(0xFF6B7280),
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

  // Status labels
  static const Map<String, String> statusLabels = {
    'pending': 'Pending',
    'claimed': 'Claimed',
    'returned': 'Returned',
    'closed': 'Closed',
    'accepted': 'Accepted',
    'rejected': 'Rejected',
    'withdrawn': 'Withdrawn',
  };
}
