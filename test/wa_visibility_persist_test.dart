import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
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
  _OkAdapter({this.rejectWhatsApp = false});

  final bool rejectWhatsApp;
  Completer<ResponseBody>? pendingWhatsApp;
  Completer<ResponseBody>? pendingVisibility;

  Map<String, dynamic> _userJson({
    required String id,
    String? whatsapp,
    bool? waVisible,
  }) => User(
    id: id,
    name: id == 'u1' ? 'Budi' : 'Akun $id',
    email: '$id@students.example',
    whatsapp: whatsapp,
    waVisible: waVisible ?? false,
  ).toJson();

  ResponseBody _userResponse({
    required String id,
    String? whatsapp,
    bool? waVisible,
  }) => ResponseBody.fromString(
    jsonEncode(_userJson(id: id, whatsapp: whatsapp, waVisible: waVisible)),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('/users/me/whatsapp')) {
      if (pendingWhatsApp != null) return pendingWhatsApp!.future;
      if (rejectWhatsApp) {
        return ResponseBody.fromString(
          jsonEncode({
            'message': 'The given data was invalid.',
            'errors': {
              'whatsapp': ['Nomor WhatsApp tidak valid.'],
            },
          }),
          422,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      final data = options.data as Map;
      final submitted = data['whatsapp'] as String?;
      final normalized = submitted == null || submitted.isEmpty
          ? null
          : submitted.replaceFirst(RegExp(r'^0'), '62');
      return _userResponse(
        id: 'u1',
        whatsapp: normalized,
        waVisible: normalized != null,
      );
    }
    if (options.path.endsWith('/wa-visibility') && pendingVisibility != null) {
      return pendingVisibility!.future;
    }
    if (options.path.endsWith('/auth/google')) {
      final token = (options.data as Map)['id_token'] as String;
      final id = token == 'account-b' ? 'u2' : 'u1';
      return ResponseBody.fromString(
        jsonEncode({
          'token': 'token-$id',
          'user': _userJson(
            id: id,
            whatsapp: id == 'u1' ? '081000000001' : '081000000002',
          ),
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'message': 'WhatsApp visibility updated'}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

User _user({required bool waVisible, String? whatsapp = '081000000001'}) =>
    User(
      id: 'u1',
      name: 'Budi',
      email: 'demo9@example.test',
      whatsapp: whatsapp,
      waVisible: waVisible,
    );

ApiClient _apiClient({bool rejectWhatsApp = false}) {
  final client = ApiClient()
    ..dio.httpClientAdapter = _OkAdapter(rejectWhatsApp: rejectWhatsApp)
    ..dio.options.connectTimeout = null
    ..dio.options.receiveTimeout = null;
  return client;
}

_OkAdapter _adapter(ApiClient api) => api.dio.httpClientAdapter as _OkAdapter;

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

Finder _whatsAppField() => find.byWidgetPredicate(
  (widget) =>
      widget is TextField && widget.decoration?.labelText == 'No. WhatsApp',
);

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
    testWidgets('EditProfileScreen: nilai bertahan saat dibuka ulang', (
      tester,
    ) async {
      final api = _apiClient();
      await _seedUser(_user(waVisible: false));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));

      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      // Storage ikut diperbarui, bukan hanya provider.
      final stored = await api.getCachedUser();
      expect(stored?.waVisible, isTrue);
      expect(auth.user?.waVisible, isTrue);

      // Buka ulang layar.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      expect(_switchValue(tester), isTrue);
    });

    testWidgets('SettingsScreen: nilai bertahan saat dibuka ulang', (
      tester,
    ) async {
      final api = _apiClient();
      await _seedUser(_user(waVisible: false));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));

      await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
      await tester.pump();

      final waSwitch = find.descendant(
        of: find.widgetWithText(ListTile, 'Tampilkan Nomor WhatsApp'),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(waSwitch).value, isFalse);
      await tester.tap(waSwitch);
      await tester.pumpAndSettle();

      final stored = await api.getCachedUser();
      expect(stored?.waVisible, isTrue);
      expect(auth.user?.waVisible, isTrue);

      await tester.pumpWidget(const SizedBox());
      final reloadedAuth = AuthProvider(api)..updateUser(stored!);
      await tester.pumpWidget(_host(const SettingsScreen(), api, reloadedAuth));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(waSwitch).value, isTrue);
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

  group('Edit WhatsApp', () {
    testWidgets(
      'nomor ternormalisasi dari respons server tersimpan dan tampil',
      (tester) async {
        final api = _apiClient();
        await _seedUser(_user(waVisible: false));
        final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
        await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
        await tester.pump();

        await tester.enterText(_whatsAppField(), '081000000003');
        await tester.tap(find.text('Simpan nomor WhatsApp'));
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(_whatsAppField()).controller!.text,
          '6281000000003',
        );
        expect(auth.user?.whatsapp, '6281000000003');
        expect((await api.getCachedUser())?.whatsapp, '6281000000003');
        expect(auth.user?.waVisible, isTrue);
      },
    );

    testWidgets('422 menampilkan pesan validasi backend', (tester) async {
      final api = _apiClient(rejectWhatsApp: true);
      await _seedUser(_user(waVisible: false));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();

      await tester.enterText(_whatsAppField(), '081000000003');
      await tester.tap(find.text('Simpan nomor WhatsApp'));
      await tester.pumpAndSettle();

      expect(find.text('Nomor WhatsApp tidak valid.'), findsOneWidget);
      expect(auth.user?.whatsapp, '081000000001');
    });

    testWidgets('mengosongkan nomor menonaktifkan toggle dan menyimpan null', (
      tester,
    ) async {
      final api = _apiClient();
      await _seedUser(_user(waVisible: true));
      final auth = AuthProvider(api)..updateUser(_user(waVisible: true));
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();

      await tester.enterText(_whatsAppField(), '');
      await tester.pump();
      final waSwitch = tester.widget<SwitchListTile>(
        find.byType(SwitchListTile),
      );
      expect(waSwitch.onChanged, isNull);
      await tester.tap(find.text('Simpan nomor WhatsApp'));
      await tester.pumpAndSettle();

      expect(auth.user?.whatsapp, isNull);
      expect(auth.user?.waVisible, isFalse);
      expect((await api.getCachedUser())?.whatsapp, isNull);
    });

    testWidgets('toggle nonaktif bila nomor tersimpan kosong di kedua layar', (
      tester,
    ) async {
      final api = _apiClient();
      final user = _user(waVisible: false, whatsapp: null);
      await _seedUser(user);
      final auth = AuthProvider(api)..updateUser(user);

      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
      await tester.pumpAndSettle();
      final waSwitch = find.descendant(
        of: find.widgetWithText(ListTile, 'Tampilkan Nomor WhatsApp'),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(waSwitch).onChanged, isNull);
    });
  });

  group('Respons WhatsApp dari sesi lama diabaikan', () {
    test('logout saat simpan tertunda mempertahankan cache kosong', () async {
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await api.saveCachedUser(_user(waVisible: false));
      final pending = _adapter(api).pendingWhatsApp = Completer<ResponseBody>();
      final session = auth.sessionRevision;
      final request = api.updateWhatsApp('081000000003');
      await Future<void>.delayed(Duration.zero);
      await auth.logout();
      expect(await api.getCachedUser(), isNull);
      pending.complete(
        _adapter(
          api,
        )._userResponse(id: 'u1', whatsapp: '6281000000003', waVisible: true),
      );
      final response = await request;
      final saved = await auth.saveUserForSession(response, session);
      if (saved && auth.isSessionActive(session)) auth.updateUser(response);

      expect(auth.user, isNull);
      expect(await api.getCachedUser(), isNull);
      auth.dispose();
    });

    test(
      'simpan lama tidak menimpa akun baru atau login ulang akun sama',
      () async {
        for (final replacementId in ['u2', 'u1']) {
          final api = _apiClient();
          final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
          await api.saveCachedUser(_user(waVisible: false));
          final pending = _adapter(api).pendingWhatsApp =
              Completer<ResponseBody>();
          final session = auth.sessionRevision;
          final request = api.updateWhatsApp('081000000003');
          await Future<void>.delayed(Duration.zero);
          await auth.logout();
          final replacement = User(
            id: replacementId,
            name: 'Akun $replacementId',
            email: '$replacementId@students.example',
            whatsapp: '081000000002',
            waVisible: false,
          );
          auth.updateUser(replacement);
          await api.saveCachedUser(replacement);
          pending.complete(
            _adapter(api)._userResponse(
              id: 'u1',
              whatsapp: '6281000000003',
              waVisible: true,
            ),
          );
          final response = await request;
          final saved = await auth.saveUserForSession(response, session);
          if (saved && auth.isSessionActive(session)) auth.updateUser(response);

          expect(auth.user?.id, replacement.id);
          expect(auth.user?.whatsapp, replacement.whatsapp);
          expect((await api.getCachedUser())?.id, replacement.id);
          expect((await api.getCachedUser())?.whatsapp, replacement.whatsapp);
          auth.dispose();
        }
      },
    );

    test('toggle visibilitas tertunda tidak mengubah sesi baru', () async {
      final api = _apiClient();
      final oldUser = _user(waVisible: false);
      final auth = AuthProvider(api)..updateUser(oldUser);
      await api.saveCachedUser(oldUser);
      final pending = _adapter(api).pendingVisibility =
          Completer<ResponseBody>();
      final session = auth.sessionRevision;
      final request = api.updateWaVisibility(true);
      await Future<void>.delayed(Duration.zero);
      await auth.logout();
      final replacement = User(
        id: 'u2',
        name: 'Akun u2',
        email: 'demo10@example.test',
        whatsapp: '081000000002',
        waVisible: false,
      );
      auth.updateUser(replacement);
      await api.saveCachedUser(replacement);
      pending.complete(
        ResponseBody.fromString(
          jsonEncode({'message': 'WhatsApp visibility updated'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      await request;
      if (auth.isSessionActive(session)) {
        final updated = auth.user!.copyWith(waVisible: true);
        final saved = await auth.saveUserForSession(updated, session);
        if (saved && auth.isSessionActive(session)) auth.updateUser(updated);
      }

      expect(auth.user?.id, replacement.id);
      expect(auth.user?.waVisible, isFalse);
      expect((await api.getCachedUser())?.id, replacement.id);
      expect((await api.getCachedUser())?.waVisible, isFalse);
      auth.dispose();
    });
  });
}
