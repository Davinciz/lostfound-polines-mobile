import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';

class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.clipBehavior = Clip.none,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: AppTheme.surfaceDecoration(
      context,
      borderRadius: borderRadius,
      paintBorder: false,
    ),
    child: Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(color: AppColors.of(context).border),
      ),
      clipBehavior: clipBehavior,
      child: child,
    ),
  );
}

class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({super.key, required this.child, this.clipBehavior});

  final Widget child;
  final Clip? clipBehavior;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardTheme = CardTheme.of(context);
    final shape = cardTheme.shape;
    final borderRadius = shape is RoundedRectangleBorder
        ? shape.borderRadius.resolve(Directionality.of(context))
        : BorderRadius.circular(theme.useMaterial3 ? 12 : 4);

    return Padding(
      padding: cardTheme.margin ?? const EdgeInsets.all(4),
      child: DecoratedBox(
        decoration: AppTheme.surfaceDecoration(
          context,
          borderRadius: borderRadius,
          paintBorder: false,
        ),
        child: Card(
          color: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape:
              shape ??
              RoundedRectangleBorder(
                borderRadius: borderRadius,
                side: BorderSide(color: AppColors.of(context).border),
              ),
          clipBehavior: clipBehavior,
          child: child,
        ),
      ),
    );
  }
}
