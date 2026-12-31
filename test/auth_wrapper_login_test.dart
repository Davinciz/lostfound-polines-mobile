import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_wrapper.dart';
import 'package:campus_lostfound_mobile/screens/auth/login_screen.dart';
import 'package:campus_lostfound_mobile/services/google_sign_in_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

class _GoogleSignIn extends GoogleSignInService {
  _GoogleSignIn() : super('fixture');

  @override
  Future<String?> signIn() async => 'fixture-google-id';
}

class _BrokenGoogleSignIn extends GoogleSignInService {
  _BrokenGoogleSignIn() : super('fixture');

  @override
  Future<String?> signIn() async => throw StateError('SDK detail');
}

void main() {
  testWidgets('unexpected Google errors show a safe message', (tester) async {
    final auth = AuthProvider(ApiClient());
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<GoogleSignInService>.value(value: _BrokenGoogleSignIn()),
        ],
        child: const MaterialApp(home: Scaffold(body: LoginScreen())),
      ),
    );
    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    expect(find.text('Terjadi kesalahan. Silakan coba lagi.'), findsOneWidget);
    expect(find.textContaining('SDK detail'), findsNothing);
  });

  const errors = <int?, String>{
    422: 'Gunakan akun Google @mhs.polines.ac.id, @dsn.polines.ac.id, atau @polines.ac.id',
    403: 'Akun diblokir: Akun dinonaktifkan',
    429: 'Terlalu banyak percobaan. Coba lagi nanti.',
    null: 'Tidak dapat terhubung ke server.',
  };

  for (final entry in errors.entries) {
    testWidgets(
      'login stays mounted and shows ${entry.key ?? 'offline'} error',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final responseGate = Completer<void>();
        final api = ApiClient();
        final auth = AuthProvider(api);
        addTearDown(auth.dispose);
        api.dio.httpClientAdapter = FakeHttpClientAdapter((
          request,
          handler,
        ) async {
          expect(request.path, '/auth/google');
          expect(request.data, {'id_token': 'fixture-google-id'});
          await responseGate.future;
          final status = entry.key;
          if (status == null) {
            handler.reject(
              DioException.connectionError(
                requestOptions: request,
                reason: 'offline fixture',
              ),
            );
          } else {
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: status,
                data: {'blocked_reason': 'Akun dinonaktifkan'},
              ),
            );
          }
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              Provider<GoogleSignInService>(create: (_) => _GoogleSignIn()),
            ],
            child: const MaterialApp(home: AuthWrapper()),
          ),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await tester.pumpAndSettle();
        final login = find.byType(LoginScreen);
        final originalState = tester.state(login);
        final button = find.text('Masuk dengan Google');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(auth.isLoading, isTrue);
        expect(tester.state(login), same(originalState));
        expect(find.text('Memproses...'), findsOneWidget);

        responseGate.complete();
        await tester.pumpAndSettle();
        expect(tester.state(login), same(originalState));
        expect(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.text(entry.value),
          ),
          findsOneWidget,
        );
        expect(button, findsOneWidget);
        expect(auth.isAuthenticated, isFalse);
      },
    );
  }
}
