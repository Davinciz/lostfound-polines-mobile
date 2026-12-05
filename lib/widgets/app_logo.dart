import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Official wordmark exported from the active FigCraft design.
class AppLogo extends StatelessWidget {
  final double width;
  const AppLogo({super.key, this.width = 180});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/images/logo/lostfound-wordmark-dark.svg'
        : 'assets/images/logo/lostfound-wordmark.svg',
    width: width,
    height: width * 65.5 / 326,
    fit: BoxFit.contain,
    semanticsLabel: 'Lost&Found',
  );
}
