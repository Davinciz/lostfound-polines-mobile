import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Official wordmark for the current theme.
class AppLogo extends StatelessWidget {
  final double width;
  const AppLogo({super.key, this.width = 180});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/images/logo/lostfound-logo-dark-simple.svg'
        : 'assets/images/logo/lostfound-logo-simple.svg',
    width: width,
    height: width * 65.5 / 326,
    fit: BoxFit.contain,
    semanticsLabel: 'Lost&Found',
  );
}
