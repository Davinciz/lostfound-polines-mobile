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
import 'package:campus_lostfound_mobile/services/theme_controller.dart';

const _storageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

/// Storage secure in-memory untuk mock channel flutter_secure_storage.
final Map<String, String> _store = {};
Completer<void>? _blockedUserWrite;
Completer<void>? _userWriteStarted;
Completer<void>? _blockedUserWriteFinished;

Completer<void> _holdNextUserWrite() {
  _blockedUserWrite = Completer<void>();
  _userWriteStarted = Completer<void>();
  _blockedUserWriteFinished = Completer<void>();
  return _blockedUserWrite!;
}

void _mockSecureStorage() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_storageChannel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        final key = args['key'] as String?;
        switch (call.method) {
          case 'write':
            if (key == 'user' && _blockedUserWrite != null) {
              final blockedWrite = _blockedUserWrite!;
              _blockedUserWrite = null;
              if (!_userWriteStarted!.isCompleted) {
                _userWriteStarted!.complete();
              }
              await blockedWrite.future;
            }
            _store[key!] = args['value'] as String;
            if (key == 'user' &&
                _blockedUserWriteFinished != null &&
                !_blockedUserWriteFinished!.isCompleted) {
              _blockedUserWriteFinished!.complete();
            }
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
  Completer<void>? whatsappRequestStarted;
  Completer<void>? visibilityRequestStarted;
  Completer<void>? googleLoginStarted;
  int visibilityRequests = 0;
  bool accountBWaVisible = false;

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
      if (pendingWhatsApp != null) {
        if (whatsappRequestStarted != null &&
            !whatsappRequestStarted!.isCompleted) {
          whatsappRequestStarted!.complete();
        }
        return pendingWhatsApp!.future;
      }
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
    if (options.path.endsWith('/wa-visibility')) {
      visibilityRequests++;
      if (pendingVisibility != null) {
        if (visibilityRequestStarted != null &&
            !visibilityRequestStarted!.isCompleted) {
          visibilityRequestStarted!.complete();
        }
        return pendingVisibility!.future;
      }
    }
    if (options.path.endsWith('/auth/google')) {
      if (googleLoginStarted != null && !googleLoginStarted!.isCompleted) {
        googleLoginStarted!.complete();
      }
      final token = (options.data as Map)['id_token'] as String;
      final id = token == 'account-b' ? 'u2' : 'u1';
      return ResponseBody.fromString(
        jsonEncode({
          'token': 'token-$id',
          'user': _userJson(
            id: id,
            whatsapp: id == 'u1' ? '081000000001' : '081000000002',
            waVisible: id == 'u2' ? accountBWaVisible : false,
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
      ChangeNotifierProvider(create: (_) => ThemeController()),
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

Future<void> _pumpAsyncRequest(WidgetTester tester) async {
  for (var frame = 0; frame < 12; frame++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _store.clear();
    _blockedUserWrite = null;
    _userWriteStarted = null;
    _blockedUserWriteFinished = null;
    SharedPreferences.setMockInitialValues({});
    _mockSecureStorage();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_storageChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  });

  for (final size in [const Size(360, 800), const Size(800, 360)]) {
    testWidgets('Settings scrolls at double text size in $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      addTearDown(auth.dispose);
      await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
      await tester.pumpAndSettle();
      final location = find.widgetWithText(ListTile, 'Izin Lokasi');
      await tester.ensureVisible(location);
      expect(tester.widget<ListTile>(location).onTap, isNull);
      expect(
        find.descendant(of: location, matching: find.byType(Switch)),
        findsNothing,
      );
      expect(find.textContaining('pengaturan perangkat'), findsOneWidget);

      final end = find.text('Versi Aplikasi');
      await tester.dragUntilVisible(
        end.hitTestable(),
        find.byType(SingleChildScrollView),
        const Offset(0, -150),
      );
      expect(end.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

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

      final toggle = find.byType(SwitchListTile);
      expect(tester.widget<SwitchListTile>(toggle).onChanged, isNotNull);
      await tester.showKeyboard(_whatsAppField());
      await tester.pumpAndSettle();
      var profileBuilds = 0;
      final previousHook = debugOnRebuildDirtyWidget;
      addTearDown(() => debugOnRebuildDirtyWidget = previousHook);
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is EditProfileScreen) profileBuilds++;
      };
      for (final draft in ['', '081000000001', '  ']) {
        await tester.enterText(_whatsAppField(), draft);
        await tester.pump();
        expect(
          tester.widget<SwitchListTile>(toggle).onChanged != null,
          draft.trim().isNotEmpty,
        );
      }
      expect(profileBuilds, 0);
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

  group('Respons WhatsApp sesi lama melalui widget handler diabaikan', () {
    testWidgets('logout saja saat simpan Edit Profil tertunda', (tester) async {
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await _seedUser(_user(waVisible: false));
      final adapter = _adapter(api);
      final pending = adapter.pendingWhatsApp = Completer<ResponseBody>();
      adapter.whatsappRequestStarted = Completer<void>();
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      await tester.enterText(_whatsAppField(), '081000000003');
      await tester.tap(find.text('Simpan nomor WhatsApp'));
      await _pumpAsyncRequest(tester);
      await adapter.whatsappRequestStarted!.future;
      await auth.logout();
      pending.complete(
        _adapter(
          api,
        )._userResponse(id: 'u1', whatsapp: '6281000000003', waVisible: true),
      );
      await _pumpAsyncRequest(tester);

      expect(auth.user, isNull);
      expect(await api.getCachedUser(), isNull);
      expect(find.text('Nomor WhatsApp berhasil disimpan.'), findsNothing);
      auth.dispose();
    });

    testWidgets('switch Edit Profil mengabaikan respons setelah ganti akun', (
      tester,
    ) async {
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await _seedUser(_user(waVisible: false));
      final adapter = _adapter(api);
      final pending = adapter.pendingVisibility = Completer<ResponseBody>();
      adapter.visibilityRequestStarted = Completer<void>();
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      await tester.tap(find.byType(SwitchListTile));
      await _pumpAsyncRequest(tester);
      await adapter.visibilityRequestStarted!.future;
      final login = auth.googleLogin('account-b');
      await _pumpAsyncRequest(tester);
      final newSession = await login;
      final switchBeforeResponse = tester
          .widget<SwitchListTile>(find.byType(SwitchListTile))
          .value;
      pending.complete(_visibilityResponse());
      await _pumpAsyncRequest(tester);

      expect(newSession.user.id, 'u2');
      expect(auth.user?.id, 'u2');
      expect(auth.user?.waVisible, isFalse);
      expect((await api.getCachedUser())?.id, 'u2');
      expect((await api.getCachedUser())?.waVisible, isFalse);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        switchBeforeResponse,
      );
      expect(find.text('Nomor WhatsApp ditampilkan'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      auth.dispose();
    });

    testWidgets(
      'switch Pengaturan mengabaikan respons setelah login ulang ID sama',
      (tester) async {
        final api = _apiClient();
        final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
        await _seedUser(_user(waVisible: false));
        final adapter = _adapter(api);
        final pending = adapter.pendingVisibility = Completer<ResponseBody>();
        adapter.visibilityRequestStarted = Completer<void>();
        await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
        await tester.pumpAndSettle();
        final waSwitch = find.descendant(
          of: find.widgetWithText(ListTile, 'Tampilkan Nomor WhatsApp'),
          matching: find.byType(Switch),
        );
        await tester.tap(waSwitch);
        await _pumpAsyncRequest(tester);
        await adapter.visibilityRequestStarted!.future;
        final login = auth.googleLogin('account-a');
        await _pumpAsyncRequest(tester);
        final newSession = await login;
        final switchBeforeResponse = tester.widget<Switch>(waSwitch).value;
        pending.complete(_visibilityResponse());
        await _pumpAsyncRequest(tester);

        expect(newSession.user.id, 'u1');
        expect(auth.user?.id, 'u1');
        expect(auth.user?.waVisible, isFalse);
        expect((await api.getCachedUser())?.id, 'u1');
        expect((await api.getCachedUser())?.waVisible, isFalse);
        expect(tester.widget<Switch>(waSwitch).value, switchBeforeResponse);
        auth.dispose();
      },
    );

    testWidgets(
      '422 sesi lama tidak menampilkan pesan atau rollback di sesi baru',
      (tester) async {
        final api = _apiClient();
        final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
        await _seedUser(_user(waVisible: false));
        final adapter = _adapter(api);
        final pending = adapter.pendingWhatsApp = Completer<ResponseBody>();
        adapter.whatsappRequestStarted = Completer<void>();
        await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
        await tester.pump();
        await tester.enterText(_whatsAppField(), '081000000003');
        await tester.tap(find.text('Simpan nomor WhatsApp'));
        await _pumpAsyncRequest(tester);
        await adapter.whatsappRequestStarted!.future;
        final login = auth.googleLogin('account-b');
        await _pumpAsyncRequest(tester);
        await login;
        final controllerBeforeResponse = tester
            .widget<TextField>(_whatsAppField())
            .controller!
            .text;
        pending.complete(_whatsAppErrorResponse());
        await _pumpAsyncRequest(tester);

        expect(find.text('Nomor WhatsApp tidak valid.'), findsNothing);
        expect(
          tester.widget<TextField>(_whatsAppField()).controller!.text,
          controllerBeforeResponse,
        );
        expect(auth.user?.id, 'u2');
        expect((await api.getCachedUser())?.id, 'u2');
        auth.dispose();
      },
    );

    testWidgets(
      '422 toggle Edit Profil sesi lama tidak menampilkan pesan atau rollback',
      (tester) async {
        final api = _apiClient();
        final auth = AuthProvider(api)..updateUser(_user(waVisible: true));
        await _seedUser(_user(waVisible: true));
        final adapter = _adapter(api);
        final pending = adapter.pendingVisibility = Completer<ResponseBody>();
        adapter.visibilityRequestStarted = Completer<void>();
        await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
        await tester.pump();

        final waSwitch = find.byType(SwitchListTile);
        expect(tester.widget<SwitchListTile>(waSwitch).value, isTrue);
        await tester.tap(waSwitch);
        await _pumpAsyncRequest(tester);
        await adapter.visibilityRequestStarted!.future;

        adapter.accountBWaVisible = false;
        final login = auth.googleLogin('account-b');
        await _pumpAsyncRequest(tester);
        final newSession = await login;
        final switchBeforeResponse =
            tester.widget<SwitchListTile>(waSwitch).value;
        expect(newSession.user.id, 'u2');
        expect(newSession.user.waVisible, isFalse);
        expect(switchBeforeResponse, isFalse);

        pending.complete(_visibilityErrorResponse());
        await _pumpAsyncRequest(tester);

        expect(find.byType(SnackBar), findsNothing);
        expect(tester.widget<SwitchListTile>(waSwitch).value, isFalse);
        expect(auth.user?.id, 'u2');
        expect(auth.user?.waVisible, isFalse);
        expect((await api.getCachedUser())?.id, 'u2');
        expect((await api.getCachedUser())?.waVisible, isFalse);
        auth.dispose();
      },
    );
  });

  group('Tulis cache profil terkoordinasi dengan sesi', () {
    testWidgets('logout menunggu tulis cache dan menghapus profil akhirnya', (
      tester,
    ) async {
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await _seedUser(_user(waVisible: false));
      final blockedWrite = _holdNextUserWrite();
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      await tester.enterText(_whatsAppField(), '081000000003');
      await tester.tap(find.text('Simpan nomor WhatsApp'));
      await _pumpAsyncRequest(tester);
      await _userWriteStarted!.future;
      final logout = auth.logout();
      var logoutFinished = false;
      unawaited(logout.then((_) => logoutFinished = true));
      await _pumpAsyncRequest(tester);
      expect(logoutFinished, isFalse);
      blockedWrite.complete();
      await _blockedUserWriteFinished!.future;
      await logout;
      await tester.pump();

      expect(auth.user, isNull);
      expect(await api.getCachedUser(), isNull);
      auth.dispose();
    });

    testWidgets('login menunggu tulis cache lalu menyimpan profil akun baru', (
      tester,
    ) async {
      final api = _apiClient();
      final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
      await _seedUser(_user(waVisible: false));
      final blockedWrite = _holdNextUserWrite();
      await tester.pumpWidget(_host(const EditProfileScreen(), api, auth));
      await tester.pump();
      await tester.enterText(_whatsAppField(), '081000000003');
      await tester.tap(find.text('Simpan nomor WhatsApp'));
      await _pumpAsyncRequest(tester);
      await _userWriteStarted!.future;
      final adapter = _adapter(api);
      adapter.googleLoginStarted = Completer<void>();
      final login = auth.googleLogin('account-b');
      await _pumpAsyncRequest(tester);
      final loginStartedBeforeCacheWriteFinished =
          adapter.googleLoginStarted!.isCompleted;
      blockedWrite.complete();
      await _blockedUserWriteFinished!.future;
      await _pumpAsyncRequest(tester);
      final newSession = await login;
      await tester.pump();

      expect(newSession.user.id, 'u2');
      expect(loginStartedBeforeCacheWriteFinished, isFalse);
      expect(auth.user?.id, 'u2');
      expect((await api.getCachedUser())?.id, 'u2');
      expect((await api.getCachedUser())?.whatsapp, '081000000002');
      auth.dispose();
    });
  });

  testWidgets('toggle Pengaturan saat logout berjalan tidak mengirim request', (
    tester,
  ) async {
    final api = _apiClient();
    final auth = AuthProvider(api)..updateUser(_user(waVisible: false));
    final lifecycle = _BlockingLifecycle();
    auth.attachSessionLifecycle(lifecycle);
    final adapter = _adapter(api);
    await tester.pumpWidget(_host(const SettingsScreen(), api, auth));
    await tester.pumpAndSettle();
    final waSwitch = find.descendant(
      of: find.widgetWithText(ListTile, 'Tampilkan Nomor WhatsApp'),
      matching: find.byType(Switch),
    );
    final logout = auth.logout();
    final valueDuringLogout = tester.widget<Switch>(waSwitch).value;
    await tester.tap(waSwitch);
    await _pumpAsyncRequest(tester);

    expect(adapter.visibilityRequests, 0);
    expect(tester.widget<Switch>(waSwitch).value, valueDuringLogout);
    lifecycle.finish();
    await logout;
    auth.dispose();
  });
}

ResponseBody _visibilityResponse() => ResponseBody.fromString(
  jsonEncode({'message': 'WhatsApp visibility updated'}),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _visibilityErrorResponse() => ResponseBody.fromString(
  jsonEncode({
    'message': 'The given data was invalid.',
    'errors': {
      'wa_visible': ['WhatsApp tidak dapat ditampilkan.'],
    },
  }),
  422,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _whatsAppErrorResponse() => ResponseBody.fromString(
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

class _BlockingLifecycle implements AuthSessionLifecycle {
  final Completer<void> _end = Completer<void>();

  @override
  Future<void> endSession() => _end.future;

  @override
  void invalidateSession() {}

  void finish() => _end.complete();
}
