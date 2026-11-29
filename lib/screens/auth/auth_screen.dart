import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../widgets/figcraft_components.dart';
import '../../widgets/app_logo.dart';
import 'login_screen.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (context, constraints) {
        final topInset = MediaQuery.paddingOf(context).top;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                constraints: BoxConstraints(minHeight: 440 + topInset),
                padding: EdgeInsets.fromLTRB(32, 227 + topInset, 32, 48),
                decoration: const BoxDecoration(
                  color: AppColors.accentYellow,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(44),
                  ),
                ),
                child: Reveal(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppLogo(width: 326),
                      const SizedBox(height: 15),
                      const Text(
                        'Barang hilang di kampus, kembali ke pemiliknya.',
                        style: TextStyle(fontSize: 14, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Reveal(
                        delay: const Duration(milliseconds: 80),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Masuk',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Gunakan akun Google Polines (mhs, dsn, atau polines.ac.id).',
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.6,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: (constraints.maxHeight - topInset - 650)
                            .clamp(32, 180)
                            .toDouble(),
                      ),
                      const Reveal(
                        delay: Duration(milliseconds: 140),
                        child: LoginScreen(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
