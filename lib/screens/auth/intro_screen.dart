import 'dart:async';

import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../widgets/app_logo.dart';
import 'auth_wrapper.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static const _fadeDuration = Duration(milliseconds: 750);
  bool _showIntro = true;
  late final Timer _introTimer;

  @override
  void initState() {
    super.initState();
    _introTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() => _showIntro = false);
      }
    });
  }

  @override
  void dispose() {
    _introTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const AuthWrapper(),
        IgnorePointer(
          ignoring: !_showIntro,
          child: ExcludeSemantics(
            child: AnimatedOpacity(
              opacity: _showIntro ? 1 : 0,
              duration: _fadeDuration,
              child: const _IntroLogo(),
            ),
          ),
        ),
      ],
    );
  }
}

class _IntroLogo extends StatelessWidget {
  const _IntroLogo();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: AppColors.of(context).bg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.92, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              child: dark
                  ? LayoutBuilder(
                      builder: (context, constraints) =>
                          AppLogo(width: constraints.maxWidth),
                    )
                  : Image.asset(
                      'assets/images/logo/lostfound-logo-simple.png',
                      fit: BoxFit.contain,
                    ),
              builder: (context, scale, child) {
                return Transform.scale(scale: scale, child: child);
              },
            ),
          ),
        ),
      ),
    );
  }
}
