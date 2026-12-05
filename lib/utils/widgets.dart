import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/time_ago.dart';
import '../screens/laporan/report_form_screen.dart';
import '../widgets/app_surface.dart';
import '../widgets/figcraft_components.dart';

class AppSnackBar {
  static void show({
    required BuildContext context,
    required String message,
    Color? backgroundColor,
    Color? foregroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: foregroundColor)),
        backgroundColor: backgroundColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  static void success(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      backgroundColor: AppColors.of(context).success,
      foregroundColor: Theme.of(context).colorScheme.onTertiary,
    );
  }

  static void error(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      backgroundColor: AppColors.of(context).danger,
      foregroundColor: Theme.of(context).colorScheme.onError,
    );
  }

  static void info(BuildContext context, String message) {
    show(
      context: context,
      message: message,
      backgroundColor: AppColors.of(context).primary,
      foregroundColor: AppColors.of(context).onPrimary,
    );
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
  int? _pressedPointer;

  void _release(PointerEvent event) {
    if (_pressedPointer != event.pointer) return;
    setState(() {
      _pressedPointer = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.disabled || widget.isLoading;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final pressed =
        !disableAnimations && !isDisabled && _pressedPointer != null;

    return Listener(
      onPointerDown: (event) {
        if (isDisabled || _pressedPointer != null) return;
        setState(() {
          _pressedPointer = event.pointer;
        });
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: AnimatedScale(
        scale: pressed ? 0.98 : 1,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: ElevatedButton(
          onPressed: isDisabled ? null : widget.onPressed,
          child: AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 160),
            layoutBuilder: (currentChild, _) => currentChild!,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween(begin: 0.9, end: 1.0).animate(animation),
                child: child,
              ),
            ),
            child: widget.isLoading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      value: disableAnimations ? 0.75 : null,
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.of(context).neutral,
                      ),
                    ),
                  )
                : Text(widget.text, key: ValueKey(widget.text)),
          ),
        ),
      ),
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.of(context).primary
              : AppColors.of(context).surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.of(context).primary
                : AppColors.of(context).border,
            width: 1,
          ),
        ),
        child: Text(
          AppColors.categoryLabels[category] ?? category,
          style: TextStyle(
            color: selected
                ? AppColors.of(context).onPrimary
                : AppColors.of(context).text,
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
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.of(context).primary
              : AppColors.of(context).surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.of(context).primary
                : AppColors.of(context).border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? AppColors.of(context).onPrimary
                : AppColors.of(context).text,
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
    final style = _resolve(key, AppColors.of(context));
    final labels = kind == StatusKind.claim
        ? AppColors.claimStatusLabels
        : AppColors.reportStatusLabels;
    final label = labels[key] ?? _capitalize(key);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedSwitcher(
        duration: duration,
        layoutBuilder: (currentChild, _) => currentChild!,
        child: Text(
          label,
          key: ValueKey(label),
          style: TextStyle(
            color: style.foreground,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  _BadgeStyle _resolve(String key, AppPalette colors) {
    if (kind == StatusKind.claim) {
      switch (key) {
        case 'pending':
          return _BadgeStyle(colors.warning, colors.warningSoft);
        case 'accepted':
        case 'returned':
          return _BadgeStyle(colors.success, colors.successSoft);
        case 'rejected':
          return _BadgeStyle(colors.danger, colors.dangerSoft);
        case 'withdrawn':
        default:
          return _BadgeStyle(colors.neutral, colors.neutralSoft);
      }
    }

    switch (key) {
      case 'pending':
        return _BadgeStyle(colors.warning, colors.warningSoft);
      case 'claimed':
        return _BadgeStyle(colors.primary, colors.primarySoft);
      case 'returned':
        return _BadgeStyle(colors.success, colors.successSoft);
      case 'closed':
      default:
        return _BadgeStyle(colors.neutral, colors.neutralSoft);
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
    final color = AppColors.of(context).reportKind(isLost);
    return Text(
      isLost ? 'KEHILANGAN' : 'MENEMUKAN',
      style: TextStyle(
        color: color,
        fontSize: 12,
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
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.of(context).primary,
      ),
      child: Text(
        _initials,
        style: TextStyle(
          color: AppColors.of(context).onPrimary,
          fontWeight: FontWeight.w600,
          fontSize: (size * 0.38).clamp(12, 40).toDouble(),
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 380),
          builder: (context, value, text) {
            final progress = disableAnimations ? 1.0 : value;
            final pop = Curves.easeOutBack.transform(progress);
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, 8 * (1 - pop)),
                  child: Transform.scale(
                    scale: 0.75 + 0.25 * pop,
                    child: Icon(
                      icon,
                      size: 64,
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Opacity(
                  opacity: Curves.easeOut.transform(progress),
                  child: text,
                ),
                if (action != null) ...[const SizedBox(height: 16), action!],
              ],
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.of(context).textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu laporan bersama (Home / Search / Laporan Saya) — Design.md §5.6.
class ReportCard extends StatefulWidget {
  final String title;
  final bool isLost;
  final dynamic status; // ReportStatus / FoundStatus
  final String? locationName;
  final DateTime? createdAt;
  final String? photoUrl;
  final String? code;
  final VoidCallback onTap;
  final Object? heroTag;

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
    this.heroTag,
  });

  @override
  State<ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<ReportCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: _thumbnail(),
    );
    final tag = widget.heroTag;
    return AnimatedScale(
      scale: _pressed && !disableAnimations ? 0.98 : 1,
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: AppSurfaceCard(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (pressed) {
            setState(() {
              _pressed = pressed;
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tag == null || disableAnimations)
                  thumbnail
                else
                  Hero(tag: tag, child: thumbnail),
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
                              widget.title,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(status: widget.status),
                        ],
                      ),
                      if (widget.code != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.code!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 4),
                      ReportTypeLabel(isLost: widget.isLost),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.of(context).textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              widget.locationName ?? 'Lokasi tidak diketahui',
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.createdAt != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              formatDate(widget.createdAt!),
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
      ),
    );
  }

  Widget _thumbnail() {
    if (widget.photoUrl != null && widget.photoUrl!.isNotEmpty) {
      return Image.network(
        widget.photoUrl!,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        frameBuilder: fadeInReportPhoto,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      width: 72,
      height: 72,
      color: AppColors.of(context).bg,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.of(context).textSecondary,
      ),
    );
  }
}

/// Open the existing unified form; report type is selected inside the form.
Future<void> openReportForm(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute(builder: (_) => const ReportFormScreen()));
