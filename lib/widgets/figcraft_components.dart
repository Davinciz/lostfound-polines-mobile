import 'package:flutter/material.dart';

import '../services/unread_badge_notifier.dart';
import '../utils/app_colors.dart';
import '../utils/time_ago.dart';

/// A short entrance that also respects the system's reduced-motion setting.
class Reveal extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final bool enabled;

  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    const entrance = Duration(milliseconds: 360);
    final wait = delay.isNegative ? Duration.zero : delay;
    final duration = entrance + wait;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: enabled ? 1 : 0),
      duration: disableAnimations || !enabled ? Duration.zero : duration,
      curve: disableAnimations || wait == Duration.zero
          ? Curves.easeOutCubic
          : Interval(
              wait.inMicroseconds / duration.inMicroseconds,
              1,
              curve: Curves.easeOutCubic,
            ),
      builder: (_, value, child) {
        final progress = disableAnimations || !enabled ? 1.0 : value;
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - progress)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Fades in report images when the first frame arrives asynchronously.
Widget fadeInReportPhoto(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) {
  if (wasSynchronouslyLoaded || MediaQuery.disableAnimationsOf(context)) {
    return child;
  }
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeOutCubic,
    child: child,
  );
}

class ReportKindBadge extends StatelessWidget {
  final bool isLost;
  const ReportKindBadge({super.key, required this.isLost});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    decoration: BoxDecoration(
      color: AppColors.accentYellow,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      isLost ? 'Hilang' : 'Ditemukan',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.onAccent,
      ),
    ),
  );
}

/// Data comes from the existing report response, including the original photo.
class FeedReportCard extends StatefulWidget {
  final String title;
  final bool isLost;
  final bool featured;
  final String? photoUrl;
  final String? location;
  final DateTime createdAt;
  final VoidCallback onTap;
  final Object? heroTag;
  const FeedReportCard({
    super.key,
    required this.title,
    required this.isLost,
    required this.createdAt,
    required this.onTap,
    this.featured = false,
    this.photoUrl,
    this.location,
    this.heroTag,
  });

  @override
  State<FeedReportCard> createState() => _FeedReportCardState();
}

class _FeedReportCardState extends State<FeedReportCard> {
  bool _pressed = false;

  Widget _photo() {
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 84,
        width: double.infinity,
        child: widget.photoUrl != null && widget.photoUrl!.isNotEmpty
            ? Image.network(
                widget.photoUrl!,
                fit: BoxFit.cover,
                frameBuilder: fadeInReportPhoto,
                errorBuilder: (_, _, _) => _placeholder(),
              )
            : _placeholder(),
      ),
    );
    final tag = widget.heroTag;
    return tag == null || MediaQuery.disableAnimationsOf(context)
        ? photo
        : Hero(tag: tag, child: photo);
  }

  Widget _placeholder() => ColoredBox(
    color: AppColors.of(context).photoPlaceholder,
    child: Center(
      child: Icon(
        Icons.image_outlined,
        color: AppColors.of(context).textSecondary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.97 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120),
    curve: Curves.easeOutCubic,
    child: Material(
      color: widget.featured
          ? AppColors.of(context).primary
          : AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(widget.featured ? 28 : 24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (pressed) => setState(() {
          _pressed = pressed;
        }),
        child: Padding(
          padding: EdgeInsets.all(widget.featured ? 20 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.featured) ...[
                Row(
                  children: [
                    ReportKindBadge(isLost: widget.isLost),
                    const Spacer(),
                    if (widget.photoUrl != null && widget.photoUrl!.isNotEmpty)
                      SizedBox(width: 84, child: _photo()),
                  ],
                ),
                const SizedBox(height: 24),
              ] else ...[
                _photo(),
                const SizedBox(height: 6),
                Text(
                  widget.isLost ? 'Hilang' : 'Ditemukan',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: widget.isLost
                        ? AppColors.of(context).labelLost
                        : AppColors.of(context).primary,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontSize: widget.featured ? 22 : 16,
                            height: 1.28,
                            fontWeight: FontWeight.bold,
                            color: widget.featured
                                ? AppColors.of(context).onPrimary
                                : AppColors.of(context).text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.location?.trim().isNotEmpty == true ? widget.location : 'Lokasi tidak diketahui'} · ${timeAgo(widget.createdAt)}',
                          style: TextStyle(
                            fontSize: widget.featured ? 13 : 12,
                            color: widget.featured
                                ? AppColors.of(context).onPrimary
                                : AppColors.of(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.featured) ...[
                    const SizedBox(width: 12),
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.accentYellow,
                      child: Icon(
                        Icons.arrow_outward,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class FeedSkeletonGrid extends StatefulWidget {
  const FeedSkeletonGrid({super.key});

  @override
  State<FeedSkeletonGrid> createState() => _FeedSkeletonGridState();
}

class _FeedSkeletonGridState extends State<FeedSkeletonGrid>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final _opacity = _pulse
      .drive(CurveTween(curve: Curves.easeInOut))
      .drive(Tween(begin: 0.45, end: 1.0));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Memuat laporan',
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      child: Column(
        children: [
          for (var row = 0; row < 2; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                spacing: 14,
                children: [
                  for (var column = 0; column < 2; column++)
                    Expanded(child: _FeedSkeletonCard(opacity: _opacity)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _FeedSkeletonCard extends StatelessWidget {
  const _FeedSkeletonCard({required this.opacity});

  final Animation<double> opacity;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: FadeTransition(
        opacity: opacity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            _block(context, width: double.infinity, height: 84, radius: 16),
            _block(context, width: 56, height: 12),
            _block(context, width: double.infinity, height: 16),
            _block(context, width: 110, height: 12),
          ],
        ),
      ),
    ),
  );

  Widget _block(
    BuildContext context, {
    required double width,
    required double height,
    double radius = 6,
  }) => SizedBox(
    width: width,
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.of(context).photoPlaceholder,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}

/// Five equally sized hit targets; reporting stays an action, not a route.
class AppBottomNav extends StatelessWidget {
  final int selectedIndex;
  final int? unreadCount;
  final ValueChanged<int> onSelect;
  final VoidCallback onReport;
  const AppBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onReport,
    this.unreadCount = 0,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(20, 10, 20, 20),
    child: Material(
      color: AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            _slot(context, 0, Icons.home_outlined, 'Beranda'),
            _slot(context, 1, Icons.search, 'Cari'),
            Expanded(
              child: Center(
                child: IconButton.filled(
                  tooltip: 'Buat laporan',
                  onPressed: onReport,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accentYellow,
                    foregroundColor: AppColors.onAccent,
                    fixedSize: const Size(56, 56),
                  ),
                  icon: const Icon(Icons.add, size: 28),
                ),
              ),
            ),
            _slot(context, 2, Icons.chat_bubble_outline, 'Chat'),
            _slot(context, 3, Icons.person_outline, 'Profil'),
          ],
        ),
      ),
    ),
  );

  Widget _slot(BuildContext context, int index, IconData icon, String label) =>
      Expanded(
        child: Center(
          child: Semantics(
            selected: selectedIndex == index,
            child: IconButton(
              tooltip: label,
              onPressed: () => onSelect(index),
              style: IconButton.styleFrom(
                fixedSize: const Size(44, 44),
                backgroundColor: selectedIndex == index
                    ? AppColors.of(context).primary
                    : AppColors.of(context).surface,
                foregroundColor: selectedIndex == index
                    ? AppColors.of(context).onPrimary
                    : AppColors.of(context).navInactive,
              ),
              icon: Badge(
                isLabelVisible:
                    index == 2 && formatUnreadBadgeCount(unreadCount) != null,
                label: Text(
                  formatUnreadBadgeCount(unreadCount) ?? '',
                  style: const TextStyle(fontSize: 12),
                ),
                backgroundColor: AppColors.accentYellow,
                textColor: AppColors.onAccent,
                child: AnimatedScale(
                  scale:
                      selectedIndex == index &&
                          !MediaQuery.disableAnimationsOf(context)
                      ? 1.08
                      : 1,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: Icon(icon, size: 24),
                ),
              ),
            ),
          ),
        ),
      );
}
