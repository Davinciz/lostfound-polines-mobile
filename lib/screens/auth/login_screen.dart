import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';
import '../home/main_tab_screen.dart';
import '../../services/google_sign_in_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLoading = false;
  bool _pressed = false;
  late final GoogleSignInService _googleSignInService;

  @override
  void initState() {
    super.initState();
    const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    _googleSignInService = GoogleSignInService(serverClientId);
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _pressed = false;
    });
    final authProvider = context.read<AuthProvider>();

    try {
      final idToken = await _googleSignInService.signIn();
      if (idToken == null) {
        setState(() => _isLoading = false);
        return;
      }

      await authProvider.googleLogin(idToken);
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainTabScreen()),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      if (statusCode == 422) {
        AppSnackBar.error(
          context,
          'Gunakan akun Google @mhs.polines.ac.id, @dsn.polines.ac.id, atau @polines.ac.id',
        );
      } else if (statusCode == 403 &&
          data is Map &&
          data['blocked_reason'] != null) {
        AppSnackBar.error(context, 'Akun diblokir: ${data['blocked_reason']}');
      } else if (statusCode == 429) {
        AppSnackBar.error(
          context,
          'Terlalu banyak percobaan. Coba lagi nanti.',
        );
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        AppSnackBar.error(context, 'Koneksi timeout. Periksa jaringan Anda.');
      } else if (e.type == DioExceptionType.connectionError) {
        AppSnackBar.error(context, 'Tidak dapat terhubung ke server.');
      } else {
        AppSnackBar.error(context, authProvider.error ?? 'Login gagal');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppSnackBar.error(context, 'Login gagal: ${e.toString()}');
    }
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() {
      _pressed = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final switchDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Listener(
          onPointerDown: _isLoading ? null : (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: AnimatedScale(
            scale: !disableAnimations && !_isLoading && _pressed ? 0.98 : 1,
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _signInWithGoogle,
              icon: AnimatedSwitcher(
                duration: switchDuration,
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                    : SvgPicture.asset(
                        'assets/images/logo/google-g.svg',
                        width: 20,
                        height: 20,
                        semanticsLabel: 'Google',
                      ),
              ),
              label: AnimatedSwitcher(
                duration: switchDuration,
                child: Text(
                  _isLoading ? 'Memproses...' : 'Masuk dengan Google',
                  key: ValueKey(_isLoading),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
