import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/login_screen.dart';
import 'package:campus_lostfound_mobile/services/google_sign_in_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// The platform interface is provided by google_sign_in. Use it to fake the SDK.
// ignore: depend_on_referenced_packages
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:provider/provider.dart';

class _GooglePlatform extends GoogleSignInPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  final ready = Completer<void>();
  int initializations = 0;
  int signOuts = 0;
  int attempts = 0;
  GoogleSignInExceptionCode code = GoogleSignInExceptionCode.canceled;

  @override
  Future<void> init(InitParameters params) {
    initializations++;
    expect(params.serverClientId, 'fixture');
    return ready.future;
  }

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    attempts++;
    throw GoogleSignInException(code: code, description: 'SDK detail');
  }

  @override
  Future<void> signOut(SignOutParams params) async {
    signOuts++;
  }
}

void main() {
  test('requires a server client ID', () {
    expect(() => GoogleSignInService(''), throwsA(isA<Exception>()));
    expect(() => GoogleSignInService('fixture'), returnsNormally);
  });

  testWidgets('Google shares init and silently handles cancel and interrupt', (
    tester,
  ) async {
    final original = GoogleSignInPlatform.instance;
    final platform = _GooglePlatform();
    GoogleSignInPlatform.instance = platform;
    addTearDown(() => GoogleSignInPlatform.instance = original);
    final service = GoogleSignInService('fixture');
    final auth = AuthProvider(ApiClient());
    addTearDown(auth.dispose);

    // Sign-out can arrive first while a login screen starts on another route.
    final signOut = service.signOut();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<GoogleSignInService>.value(
            value: GoogleSignInService('fixture'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: LoginScreen())),
      ),
    );
    final login = find.text('Masuk dengan Google');
    await tester.tap(login);
    await tester.pump();
    expect(platform.initializations, 1);
    expect(platform.signOuts, 0);
    expect(platform.attempts, 0);

    platform.ready.complete();
    await tester.pumpAndSettle();
    await signOut;
    expect(platform.signOuts, 1);
    expect(platform.attempts, 1);
    expect(login, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    platform.code = GoogleSignInExceptionCode.interrupted;
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(platform.initializations, 1);
    expect(platform.attempts, 2);
    expect(login, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(auth.isAuthenticated, isFalse);
  });
}
