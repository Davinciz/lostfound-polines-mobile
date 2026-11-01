import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../widgets/figcraft_components.dart';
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
                padding: EdgeInsets.fromLTRB(24, 80 + topInset, 24, 60),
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
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.search,
                          color: AppColors.accentYellow,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 36),
                      Text(
                        'Lost &\nFound',
                        style: Theme.of(context).textTheme.displayLarge
                            ?.copyWith(height: 1.15),
                      ),
                      const SizedBox(height: 24),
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
                      Text(
                        'Masuk',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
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
                      SizedBox(
                        height: (constraints.maxHeight - topInset - 650)
                            .clamp(32, 180)
                            .toDouble(),
                      ),
                      const LoginScreen(),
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
