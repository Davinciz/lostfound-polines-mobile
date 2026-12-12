import 'dart:async';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';
import 'package:campus_lostfound_mobile/services/google_sign_in_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Google extends GoogleSignInService {
  _Google() : super('fixture');

  final finish = Completer<void>();
  int signOuts = 0;

  @override
  Future<void> signOut() {
    signOuts++;
    return finish.future;
  }
}

void main() {
  testWidgets('logout disables profile actions and removes protected routes', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => null,
    );
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'fixture'});
    final api = ApiClient();
    final auth = AuthProvider(api)..updateUser(User(id: 'user', name: 'Budi'));
    addTearDown(auth.dispose);
    final google = _Google();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<GoogleSignInService>.value(value: google),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Protected route')),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute(builder: (_) => const ProfilScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final logout = find.widgetWithText(OutlinedButton, 'Keluar');
    await tester.ensureVisible(logout);
    final startLogout = tester.widget<OutlinedButton>(logout).onPressed!;
    startLogout();
    startLogout();
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    await tester.tap(
      find.descendant(of: dialog, matching: find.text('Keluar')).last,
    );
    await tester.pumpAndSettle();

    expect(auth.isLoggingOut, isTrue);
    expect(google.signOuts, 1);
    expect(tester.widget<OutlinedButton>(logout).onPressed, isNull);
    final settings = find.widgetWithText(ListTile, 'Pengaturan');
    expect(tester.widget<ListTile>(settings).enabled, isFalse);
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);

    google.finish.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Protected route', skipOffstage: false), findsNothing);
    expect(navigator.currentState!.canPop(), isFalse);
    expect(await api.isAuthenticated(), isFalse);
  });
}
