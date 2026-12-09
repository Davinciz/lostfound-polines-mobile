import 'package:flutter/material.dart';

import '../services/unread_badge_notifier.dart';
import '../utils/app_colors.dart';
import '../utils/time_ago.dart';
import 'app_surface.dart';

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
      color: AppColors.of(context).reportKindBackground(isLost),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      isLost ? 'Hilang' : 'Ditemukan',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.of(context).reportKind(isLost),
      ),
    ),
  );
}

class ReportCardMetadata extends StatelessWidget {
  const ReportCardMetadata({
    super.key,
    required this.location,
    required this.timeLabel,
    this.topSpacing = 4,
    this.fontSize,
  });

  final String? location;
  final String? timeLabel;
  final double topSpacing;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final location = this.location?.trim() ?? '';
    final time = timeLabel?.trim() ?? '';
    if (location.isEmpty && time.isEmpty) return const SizedBox.shrink();

    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).textSecondary,
      fontSize: fontSize,
    );
    return Padding(
      padding: EdgeInsets.only(top: topSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (location.isNotEmpty)
            Text(
              location,
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (location.isNotEmpty && time.isNotEmpty) const SizedBox(height: 4),
          if (time.isNotEmpty)
            Text(
              time,
              style: style?.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

/// Data comes from the existing report response, including the original photo.
class FeedReportCard extends StatefulWidget {
  final String title;
  final bool isLost;
  final bool featured;
  final String? photoUrl;
  final String? location;
  final DateTime? createdAt;
  final VoidCallback onTap;
  final Object? heroTag;
  const FeedReportCard({
    super.key,
    required this.title,
    required this.isLost,
    this.createdAt,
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
    child: AppSurface(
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
                    color: AppColors.of(context).reportKind(widget.isLost),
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
                            color: AppColors.of(context).text,
                          ),
                        ),
                        ReportCardMetadata(
                          location: widget.location,
                          timeLabel: widget.createdAt == null
                              ? null
                              : timeAgo(widget.createdAt!),
                          fontSize: widget.featured ? 13 : null,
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

/// Centers tab feedback and keeps its actions reachable on short viewports.
class ScrollableTabState extends StatelessWidget {
  const ScrollableTabState({
    super.key,
    required this.bottomClearance,
    required this.child,
  });

  final double bottomClearance;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomClearance),
          child: child,
        ),
      ),
    ],
  );
}

/// Four tab destinations and a central report action.
class AppBottomNav extends StatelessWidget {
  static const height = 68.0;
  static const bottomGap = 10.0;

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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = StadiumBorder(
      side: BorderSide(
        color: isDark ? const Color(0xFF2E2E2E) : const Color(0xFFE2E8F0),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, bottomGap),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: shape,
            color: isDark ? const Color(0xFF18181B) : Colors.white,
            shadows: isDark
                ? const [
                    BoxShadow(
                      color: Color.from(alpha: 0.55, red: 0, green: 0, blue: 0),
                      blurRadius: 22,
                      offset: Offset(0, 8),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color.from(alpha: 0.12, red: 0, green: 0, blue: 0),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Color.from(alpha: 0.06, red: 0, green: 0, blue: 0),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          // The decoration only hits within the stadium. Clip the button
          // hit regions and ink to that same path, leaving the shadow outside.
          child: ClipPath.shape(
            shape: shape,
            child: Material(
              type: MaterialType.transparency,
              child: SizedBox(
                height: height,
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
          ),
        ),
      ),
    );
  }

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
                    : Colors.transparent,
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
