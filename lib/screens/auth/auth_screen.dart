import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import 'login_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                                  'assets/images/logo/lostfound-logo-simple.png',
                                  width: 260,
                                  fit: BoxFit.contain,
                                  semanticLabel: 'Campus Lost & Found',
                                ),
                                const SizedBox(height: 16),
                Text(
                  'Laporkan barang hilang/ditemukan dengan mudah',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 48),
                const LoginScreen(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
