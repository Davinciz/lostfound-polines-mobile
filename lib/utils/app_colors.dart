import 'package:flutter/material.dart';

/// Design tokens — palet hitam-kuning (Design.md §2.1, light mode).
///
/// Nilai lama yang masih dipakai di kode dipertahankan sebagai alias ke token
/// baru supaya tidak ada pemakaian yang putus; pemakaian baru sebaiknya memakai
/// nama token di bawah.
class AppColors {
  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }

  // Brand / aksi utama
  static const Color primary = Color(0xFF111111); // hitam
  static const Color primaryDark = Color(0xFF000000);
  static const Color primarySoft = Color(0xFFFFF3B0);
  static const Color accentYellow = Color(0xFFF5C400);
  static const Color onAccent = primary;

  static const Color navInactive = textSecondary;
  static const Color photoPlaceholder = Color(0xFFE8ECF1);
  static const Color labelLost = warning;
  static const Color textOnInk = Color(0xFFCFCABF);

  // Status semantik
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFEAF7EE);
  static const Color warning = Color(0xFFA84106);
  static const Color warningSoft = Color(0xFFFFF1E6);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color neutral = Color(0xFF475467);
  static const Color neutralSoft = Color(0xFFEEF0F3);

  // Dasar
  static const Color bg = Color(0xFFF4F5F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color text = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF526071);
  static const Color border = Color(0xFFE2E8F0);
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

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color bg;
  final Color surface;
  final Color primary;
  final Color primaryDark;
  final Color onPrimary;
  final Color accentYellow;
  final Color primarySoft;
  final Color text;
  final Color textSecondary;
  final Color navInactive;
  final Color border;
  final Color photoPlaceholder;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color neutral;
  final Color neutralSoft;
  final Color disabled;

  const AppPalette({
    required this.bg,
    required this.surface,
    required this.primary,
    required this.primaryDark,
    required this.onPrimary,
    required this.accentYellow,
    required this.primarySoft,
    required this.text,
    required this.textSecondary,
    required this.navInactive,
    required this.border,
    required this.photoPlaceholder,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.neutral,
    required this.neutralSoft,
    required this.disabled,
  });

  Color get labelLost => warning;

  Color reportKind(bool isLost) => isLost ? labelLost : success;

  Color reportKindBackground(bool isLost) => isLost ? warningSoft : successSoft;

  static const light = AppPalette(
    bg: AppColors.bg,
    surface: AppColors.surface,
    primary: AppColors.primary,
    primaryDark: AppColors.primaryDark,
    onPrimary: AppColors.onPrimary,
    accentYellow: AppColors.accentYellow,
    primarySoft: AppColors.primarySoft,
    text: AppColors.text,
    textSecondary: AppColors.textSecondary,
    navInactive: AppColors.navInactive,
    border: AppColors.border,
    photoPlaceholder: AppColors.photoPlaceholder,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
    danger: AppColors.danger,
    dangerSoft: AppColors.dangerSoft,
    neutral: AppColors.neutral,
    neutralSoft: AppColors.neutralSoft,
    disabled: AppColors.disabled,
  );

  static const dark = AppPalette(
    bg: Color(0xFF0A0A0A),
    surface: Color(0xFF141414),
    primary: Color(0xFFF5C400),
    primaryDark: Color(0xFFD9A600),
    onPrimary: Color(0xFF111111),
    accentYellow: Color(0xFFF5C400),
    primarySoft: Color(0xFF3A2C05),
    text: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFA3A3A3),
    navInactive: Color(0xFF737373),
    border: Color(0xFF262626),
    photoPlaceholder: Color(0xFF1F1F1F),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF12271C),
    warning: Color(0xFFFB923C),
    warningSoft: Color(0xFF2A1E11),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF2A161A),
    neutral: Color(0xFF9AA3B8),
    neutralSoft: Color(0xFF232838),
    disabled: Color(0xFF383838),
  );

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? primary,
    Color? primaryDark,
    Color? onPrimary,
    Color? accentYellow,
    Color? primarySoft,
    Color? text,
    Color? textSecondary,
    Color? navInactive,
    Color? border,
    Color? photoPlaceholder,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? neutral,
    Color? neutralSoft,
    Color? disabled,
  }) => AppPalette(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    primary: primary ?? this.primary,
    primaryDark: primaryDark ?? this.primaryDark,
    onPrimary: onPrimary ?? this.onPrimary,
    accentYellow: accentYellow ?? this.accentYellow,
    primarySoft: primarySoft ?? this.primarySoft,
    text: text ?? this.text,
    textSecondary: textSecondary ?? this.textSecondary,
    navInactive: navInactive ?? this.navInactive,
    border: border ?? this.border,
    photoPlaceholder: photoPlaceholder ?? this.photoPlaceholder,
    success: success ?? this.success,
    successSoft: successSoft ?? this.successSoft,
    warning: warning ?? this.warning,
    warningSoft: warningSoft ?? this.warningSoft,
    danger: danger ?? this.danger,
    dangerSoft: dangerSoft ?? this.dangerSoft,
    neutral: neutral ?? this.neutral,
    neutralSoft: neutralSoft ?? this.neutralSoft,
    disabled: disabled ?? this.disabled,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accentYellow: Color.lerp(accentYellow, other.accentYellow, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      navInactive: Color.lerp(navInactive, other.navInactive, t)!,
      border: Color.lerp(border, other.border, t)!,
      photoPlaceholder: Color.lerp(
        photoPlaceholder,
        other.photoPlaceholder,
        t,
      )!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralSoft: Color.lerp(neutralSoft, other.neutralSoft, t)!,
      disabled: Color.lerp(disabled, other.disabled, t)!,
    );
  }
}
