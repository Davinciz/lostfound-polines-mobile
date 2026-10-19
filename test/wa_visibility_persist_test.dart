import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/profil/edit_profile_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/settings_screen.dart';

const _storageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

/// Storage secure in-memory untuk mock channel flutter_secure_storage.
final Map<String, String> _store = {};

void _mockSecureStorage() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_storageChannel, (call) async {
    final args = (call.arguments as Map?) ?? {};
    final key = args['key'] as String?;
    switch (call.method) {
      case 'write':
        _store[key!] = args['value'] as String;
        return null;
      case 'read':
        return _store[key];
      case 'delete':
        _store.remove(key);
        return null;
      case 'containsKey':
        return _store.containsKey(key);
    }
    return null;
  });
}

/// Adapter Dio palsu: semua request sukses tanpa jaringan.
class _OkAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'ok': true}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

User _user({required bool waVisible}) => User(
      id: 'u1',
      name: 'Budi',
      email: 'demo9@example.test',
      whatsapp: '08123',
      waVisible: waVisible,
    );

ApiClient _apiClient() {
  final client = ApiClient()..dio.httpClientAdapter = _OkAdapter();
  return client;
}

Future<void> _seedUser(User user) async {
  _store['user'] = jsonEncode(user.toJson());
}

Widget _host(Widget screen, ApiClient apiClient, AuthProvider auth) {
  return MultiProvider(
    providers: [
      Provider<ApiClient>.value(value: apiClient),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
    ],
    child: MaterialApp(home: screen),
  );
}

bool _switchValue(WidgetTester tester) {
  final tile = tester.widget<SwitchListTile>(
    find.widgetWithText(SwitchListTile, 'Tampilkan nomor WhatsApp'),
  );
  return tile.value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _store.clear();
    SharedPreferences.setMockInitialValues({});
    _mockSecureStorage();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_storageChannel, null);
  });

  group('wa_visible tersimpan setelah toggle', () {
    testWidgets('EditProfileScreen: nilai bertahan saat dibuka ulang',
        (tester) async {
      final api = _apiClient();
      await _seedUser(_user(waVisible: false));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));

      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.byType(SwitchListTile));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      // Storage ikut diperbarui, bukan hanya provider.
      final stored = await tester.runAsync(() => api.getCachedUser());
      expect(stored?.waVisible, isTrue);
      expect(auth.user?.waVisible, isTrue);

      // Buka ulang layar.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      expect(_switchValue(tester), isTrue);
    });

    testWidgets('SettingsScreen: nilai bertahan saat dibuka ulang',
        (tester) async {
      final api = _apiClient();
      await _seedUser(_user(waVisible: false));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));

      await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(
          find.widgetWithText(SwitchListTile, 'Tampilkan nomor WhatsApp'),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      final stored = await tester.runAsync(() => api.getCachedUser());
      expect(stored?.waVisible, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
      await tester.pumpAndSettle();
      expect(_switchValue(tester), isTrue);
    });

    test('saveCachedUser + copyWith mempertahankan field lain', () async {
      final api = _apiClient();
      final original = _user(waVisible: false);
      await _seedUser(original);

      final updated = (await api.getCachedUser())!.copyWith(waVisible: true);
      await api.saveCachedUser(updated);

      final reloaded = (await api.getCachedUser())!;
      expect(reloaded.waVisible, isTrue);
      expect(reloaded.id, original.id);
      expect(reloaded.name, original.name);
      expect(reloaded.whatsapp, original.whatsapp);
    });
  });
}
