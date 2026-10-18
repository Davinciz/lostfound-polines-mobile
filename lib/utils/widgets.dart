import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../utils/time_ago.dart';
import '../screens/laporan/lost_report_form_screen.dart';
import '../screens/laporan/found_report_form_screen.dart';

class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: Colors.black45,
            child: Center(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppColors.primary),
                      if (message != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          message!,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AppSnackBar {
  static void show({
    required BuildContext context,
    required String message,
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? AppColors.text,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  static void success(BuildContext context, String message) {
    show(context: context, message: message, backgroundColor: AppColors.success);
  }

  static void error(BuildContext context, String message) {
    show(context: context, message: message, backgroundColor: AppColors.danger);
  }

  static void info(BuildContext context, String message) {
    show(context: context, message: message, backgroundColor: AppColors.primary);
  }
}

/// Tombol primary (Design.md §2.6) dengan state loading & disabled.
class LoadingButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isLoading;
  final bool disabled;

  const LoadingButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.disabled = false,
  });

  @override
  State<LoadingButton> createState() => _LoadingButtonState();
}

class _LoadingButtonState extends State<LoadingButton> {
  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.disabled || widget.isLoading;

    return ElevatedButton(
      onPressed: isDisabled ? null : widget.onPressed,
      child: widget.isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(widget.text),
    );
  }
}

/// Chip kategori netral (Design.md §2.5): aktif = bg primary, teks putih;
/// tidak aktif = outline border.
class CategoryChip extends StatelessWidget {
  final String category;
  final bool selected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          AppColors.categoryLabels[category] ?? category,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Chip filter generik (jenis: Semua/Hilang/Ditemukan).
class FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const FilterChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Status badge (Design.md §2.4).
///
/// [kind] memilih mapping: laporan (Pending/Claimed/Returned/Closed) atau
/// claim (Menunggu/Diterima/Diserahkan/Ditolak/Dibatalkan).
enum StatusKind { report, claim }

class StatusBadge extends StatelessWidget {
  final dynamic status; // String atau enum
  final StatusKind kind;

  const StatusBadge({
    super.key,
    required this.status,
    this.kind = StatusKind.report,
  });

  @override
  Widget build(BuildContext context) {
    final key = status.toString().split('.').last.toLowerCase();
    final style = _resolve(key);
    final labels = kind == StatusKind.claim
        ? AppColors.claimStatusLabels
        : AppColors.reportStatusLabels;
    final label = labels[key] ?? _capitalize(key);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: style.foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  _BadgeStyle _resolve(String key) {
    if (kind == StatusKind.claim) {
      switch (key) {
        case 'pending':
          return const _BadgeStyle(AppColors.warning, AppColors.warningSoft);
        case 'accepted':
        case 'returned':
          return const _BadgeStyle(AppColors.success, AppColors.successSoft);
        case 'rejected':
          return const _BadgeStyle(AppColors.danger, AppColors.dangerSoft);
        case 'withdrawn':
        default:
          return const _BadgeStyle(AppColors.neutral, AppColors.neutralSoft);
      }
    }

    switch (key) {
      case 'pending':
        return const _BadgeStyle(AppColors.warning, AppColors.warningSoft);
      case 'claimed':
        return const _BadgeStyle(AppColors.primary, AppColors.primarySoft);
      case 'returned':
        return const _BadgeStyle(AppColors.success, AppColors.successSoft);
      case 'closed':
      default:
        return const _BadgeStyle(AppColors.neutral, AppColors.neutralSoft);
    }
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }
}

class _BadgeStyle {
  final Color foreground;
  final Color background;
  const _BadgeStyle(this.foreground, this.background);
}

/// Label jenis laporan: "KEHILANGAN" (warning) / "MENEMUKAN" (success).
class ReportTypeLabel extends StatelessWidget {
  final bool isLost;

  const ReportTypeLabel({super.key, required this.isLost});

  @override
  Widget build(BuildContext context) {
    final color = isLost ? AppColors.warning : AppColors.success;
    return Text(
      isLost ? 'KEHILANGAN' : 'MENEMUKAN',
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
  }
}

/// Avatar inisial dengan gradasi hitam → kuning.
class InitialsAvatar extends StatelessWidget {
  final String? name;
  final double size;

  const InitialsAvatar({super.key, this.name, this.size = 40});

  String get _initials {
    final n = (name ?? '').trim();
    if (n.isEmpty) return '?';
    final parts = n.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length == 1) {
      return parts.first.characters.take(2).toString().toUpperCase();
    }
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.accentYellow],
        ),
      ),
      child: Text(
        _initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.38,
        ),
      ),
    );
  }
}

/// Judul section.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Empty state seragam.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu laporan bersama (Home / Search / Laporan Saya) — Design.md §5.6.
class ReportCard extends StatelessWidget {
  final String title;
  final bool isLost;
  final dynamic status; // ReportStatus / FoundStatus
  final String? locationName;
  final DateTime? createdAt;
  final String? photoUrl;
  final String? code;
  final VoidCallback onTap;

  const ReportCard({
    super.key,
    required this.title,
    required this.isLost,
    required this.status,
    required this.onTap,
    this.locationName,
    this.createdAt,
    this.photoUrl,
    this.code,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _thumbnail(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: status),
                      ],
                    ),
                    if (code != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        code!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 4),
                    ReportTypeLabel(isLost: isLost),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            locationName ?? 'Lokasi tidak diketahui',
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (createdAt != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            timeAgo(createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumbnail() {
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return Image.network(
        photoUrl!,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      width: 72,
      height: 72,
      color: AppColors.bg,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Bottom sheet pilihan jenis laporan (Design.md §5.6, radius 16).
Future<void> showLaporSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.warningSoft,
              child: Icon(Icons.looks_one, color: AppColors.warning),
            ),
            title: const Text('Barang Hilang'),
            subtitle: const Text('Lapor barang yang hilang'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LostReportFormScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.successSoft,
              child: Icon(Icons.looks_two, color: AppColors.success),
            ),
            title: const Text('Barang Ditemukan'),
            subtitle: const Text('Lapor barang yang ditemukan'),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const FoundReportFormScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}