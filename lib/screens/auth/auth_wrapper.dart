import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import 'auth_screen.dart';
import '../home/main_tab_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _checkingAuth = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuth();
    });
  }

  Future<void> _checkAuth() async {
    await context.read<AuthProvider>().checkAuth();
    if (mounted) setState(() => _checkingAuth = false);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        if (_checkingAuth ||
            !authProvider.isAuthenticated && authProvider.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final content = authProvider.isAuthenticated
            ? const MainTabScreen()
            : const AuthScreen();
        if (!authProvider.hasNetworkError) return content;

        return Column(
          children: [
            MaterialBanner(
              content: Text(
                authProvider.error ?? 'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
              ),
              actions: [
                TextButton(
                  onPressed: authProvider.isLoading ? null : _checkAuth,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
            Expanded(child: content),
          ],
        );
      },
    );
  }
}
