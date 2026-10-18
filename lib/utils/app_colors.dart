import 'package:flutter/material.dart';

class AppColors {
  // Primary colors from PRD
  static const Color primary = Color(0xFF2563EB); // Biru
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color primaryDark = Color(0xFF1D4ED8);

  // Status colors
  static const Color returned = Color(0xFF10B981); // Hijau
  static const Color pending = Color(0xFFF59E0B); // Oranye
  static const Color claimed = Color(0xFFF59E0B); // Oranye
  static const Color rejected = Color(0xFFEF4444); // Merah
  static const Color withdrawn = Color(0xFF6B7280); // Abu

  // Text colors
  static const Color textPrimary = Color(0xFF1F2937); // Abu gelap
  static const Color textSecondary = Color(0xFF6B7280); // Abu
  static const Color textLight = Color(0xFF9CA3AF); // Abu lebih terang

  // Background
  static const Color background = Color(0xFFF3F4F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color cardBackground = Color(0xFFFFFFFF);

  // Additional tokens (added for chat UI; existing values above unchanged)
  static const Color accentYellow = Color(0xFFF5C400);
  static const Color border = Color(0xFFE5E5E5);
  static const Color text = Color(0xFF1F2937);

  // Category colors
  static const Map<String, Color> categoryColors = {
    'buku': Color(0xFF3B82F6),        // Biru
    'elektronik': Color(0xFF8B5CF6),  // Ungu
    'jaket_kemeja': Color(0xFFEC4899), // Pink
    'dompet': Color(0xFFF59E0B),      // Oranye
    'aksesoris': Color(0xFF10B981),   // Hijau
    'alat_tulis': Color(0xFF6B7280),  // Abu
    'lainnya': Color(0xFF6B7280),     // Abu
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