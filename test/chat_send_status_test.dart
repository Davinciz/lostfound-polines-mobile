import 'dart:async';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/utils/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

ChatMessage _serverMessage(
  String id,
  String text, {
  String senderId = 'me',
  DateTime? createdAt,
  String? imageUrl,
  bool read = false,
}) {
  final time = (createdAt ?? DateTime.now()).toUtc().toIso8601String();
  return ChatMessage.fromJson({
    'id': id,
    'conversation_id': 'conversation-one',
    'sender_id': senderId,
    'message': text,
    'image_url': ?imageUrl,
    'read_at': read ? time : null,
    'created_at': time,
    'updated_at': time,
  });
}

DioException _sendFailure(int statusCode, {String? reason}) {
  final request = RequestOptions(
    path: '/conversations/conversation-one/messages',
  );
  return DioException(
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: statusCode,
      data: {'reason': ?reason, 'message': 'Gagal mengirim pesan'},
    ),
  );
}

class _SendApi extends ApiClient {
  _SendApi({this.initialMessages = const []});

  final List<ChatMessage> initialMessages;
  final List<ChatMessage> latestOnRetry = [];
  final List<Object> sendOutcomes = [];
  final List<File?> sentImages = [];
  int getMessagesCalls = 0;
  int sendCalls = 0;

  @override
  Future<void> markConversationRead(String conversationId) async {}

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async {
    getMessagesCalls++;
    if (getMessagesCalls == 1) return initialMessages;
    return latestOnRetry;
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    String message, {
    File? image,
  }) async {
    sendCalls++;
    sentImages.add(image);
    if (sendOutcomes.isEmpty) {
      return _serverMessage('server-$sendCalls', message);
    }
    final outcome = sendOutcomes.removeAt(0);
    if (outcome is Completer<ChatMessage>) return outcome.future;
    if (outcome is DioException) throw outcome;
    return outcome as ChatMessage;
  }
}

class _SendChatService extends ChatService {
  // The superclass uses a private field-formal parameter name.
  // ignore: use_super_parameters
  _SendChatService(ApiClient api) : super(api);

  final _messageController = StreamController<ChatMessage>.broadcast();

  void addMessage(ChatMessage message) => _messageController.add(message);

  @override
  Stream<ChatMessage> get messageStream => _messageController.stream;

  @override
  Future<void> subscribe(
    String conversationId, {
    required Object owner,
  }) async {}

  @override
  Future<void> unsubscribe(
    String conversationId, {
    required Object owner,
  }) async {}

  @override
  Future<void> dispose() async {
    await _messageController.close();
    await super.dispose();
  }
}

Future<_SendChatService> _pumpChat(
  WidgetTester tester,
  _SendApi api, {
  ValueNotifier<bool>? canSend,
}) async {
  late _SendChatService service;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<ChatService>(
          create: (_) => service = _SendChatService(api),
          dispose: (_, value) => value.dispose(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api)..updateUser(User(id: 'me')),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: ValueListenableBuilder<bool>(
          valueListenable: canSend ?? ValueNotifier(true),
          builder: (_, sendEnabled, _) => ChatScreen(
            conversationId: 'conversation-one',
            otherUser: User(id: 'other', name: 'Pelapor'),
            canSend: sendEnabled,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

Finder _sendButton() => find.ancestor(
  of: find.byIcon(Icons.send),
  matching: find.byType(IconButton),
);

Future<void> _sendText(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
  await tester.tap(_sendButton());
  await tester.pump();
}

Future<Directory> _mockPhotoPicker() async {
  final directory = Directory.systemTemp.createTempSync('chat-picker-test-');
  final original = File('${directory.path}/original.png');
  original.writeAsBytesSync(img.encodePng(img.Image(width: 500, height: 1600)));
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  messenger.setMockMethodCallHandler(picker, (call) async {
    expect(call.method, 'pickImage');
    return original.path;
  });
  messenger.setMockMethodCallHandler(pathProvider, (call) async {
    expect(call.method, 'getTemporaryDirectory');
    return directory.path;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(picker, null);
    messenger.setMockMethodCallHandler(pathProvider, null);
    directory.deleteSync(recursive: true);
  });
  return directory;
}

Future<void> _attachPhoto(WidgetTester tester, Directory directory) async {
  await tester.tap(find.byTooltip('Lampirkan foto'));
  await tester.pumpAndSettle();
  expect(find.text('Kamera'), findsOneWidget);
  await tester.runAsync(() async {
    await tester.tap(find.text('Galeri'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    while (find.byTooltip('Hapus lampiran').evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await tester.pump();
    }
    expect(find.byTooltip('Hapus lampiran'), findsOneWidget);
    final image = tester.widget<Image>(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'Pratinjau foto',
      ),
    );
    final file = (image.image as FileImage).file;
    expect(file.path, startsWith(directory.path));
    expect(file.lengthSync(), lessThanOrEqualTo(2048 * 1024));
    final jpeg = img.decodeJpg(file.readAsBytesSync())!;
    expect([jpeg.width, jpeg.height], [400, 1280]);
  });
  await tester.pumpAndSettle();
}

const _photoUrl = 'https://example.test/api/messages/photo-server/image';

void main() {
  testWidgets('draft updates send controls without rebuilding messages', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _SendApi(
      initialMessages: [_serverMessage('first', 'Pesan sebelumnya')],
    );
    await _pumpChat(tester, api);
    expect(find.text('Pesan sebelumnya'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);

    final field = find.byType(TextField);
    await tester.showKeyboard(field);
    await tester.pumpAndSettle();
    final builds = <Type>[];
    final previousHook = debugOnRebuildDirtyWidget;
    addTearDown(() => debugOnRebuildDirtyWidget = previousHook);
    debugOnRebuildDirtyWidget = (element, _) {
      builds.add(element.widget.runtimeType);
    };

    VoidCallback? send() => tester.widget<IconButton>(_sendButton()).onPressed;
    expect(send(), isNull);
    expect(tester.widget<TextField>(field).onSubmitted, isNull);

    await tester.enterText(field, 'Halo');
    await tester.pump();
    expect(send(), isNotNull);
    expect(tester.widget<TextField>(field).onSubmitted, isNotNull);
    expect(tester.widget<TextField>(field).decoration!.counterText, isEmpty);

    await tester.enterText(field, 'a' * 1900);
    await tester.pump();
    expect(find.text('1900/2000'), findsNothing);
    await tester.enterText(field, 'a' * 1901);
    await tester.pump();
    expect(find.text('1901/2000'), findsOneWidget);
    expect(send(), isNotNull);

    await tester.enterText(field, '   ');
    await tester.pump();
    expect(send(), isNull);
    expect(tester.widget<TextField>(field).onSubmitted, isNull);
    expect(find.text('1901/2000'), findsNothing);
    expect(api.sendCalls, 0);
    expect(builds, isNot(contains(ListView)));
    expect(builds, isNot(contains(ChatScreen)));

    await tester.enterText(field, 'Pesan dari keyboard');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(api.sendCalls, 1);
    expect(find.text('Pesan dari keyboard'), findsOneWidget);
    expect(send(), isNull);
  });

  testWidgets('new bubble entrance survives HTTP ID reconciliation', (
    tester,
  ) async {
    final api = _SendApi();
    final acknowledgement = Completer<ChatMessage>();
    api.sendOutcomes.add(acknowledgement);
    await _pumpChat(tester, api);

    final sendScale = find.ancestor(
      of: _sendButton(),
      matching: find.byType(AnimatedScale),
    );
    expect(tester.widget<AnimatedScale>(sendScale).scale, 0.92);
    await tester.enterText(find.byType(TextField), 'Pesan baru');
    await tester.pump();
    expect(tester.widget<AnimatedScale>(sendScale).scale, 1);
    await tester.tap(_sendButton());
    await tester.pump();

    final opacity = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(opacity).opacity, 0);
    await tester.pump(const Duration(milliseconds: 40));
    final beforeAck = tester.widget<Opacity>(opacity).opacity;
    expect(beforeAck, allOf(greaterThan(0), lessThan(1)));
    acknowledgement.complete(_serverMessage('confirmed', 'Pesan baru'));
    await tester.pump();
    expect(
      tester.widget<Opacity>(opacity).opacity,
      greaterThanOrEqualTo(beforeAck),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(opacity).opacity, 1);
    expect(find.text('Pesan baru'), findsOneWidget);
  });

  testWidgets(
    'photo preview enables send, can be removed and hides in read-only',
    (tester) async {
      final canSend = ValueNotifier(true);
      addTearDown(canSend.dispose);
      final directory = await _mockPhotoPicker();
      await _pumpChat(tester, _SendApi(), canSend: canSend);
      expect(tester.widget<IconButton>(_sendButton()).onPressed, isNull);

      await _attachPhoto(tester, directory);
      expect(find.text('Tulis caption (opsional)'), findsOneWidget);
      expect(tester.widget<IconButton>(_sendButton()).onPressed, isNotNull);
      await tester.tap(find.byTooltip('Hapus lampiran'));
      await tester.pump();
      expect(find.byTooltip('Hapus lampiran'), findsNothing);
      expect(tester.widget<IconButton>(_sendButton()).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Pesan teks');
      await tester.pump();
      expect(tester.widget<IconButton>(_sendButton()).onPressed, isNotNull);
      await _attachPhoto(tester, directory);

      canSend.value = false;
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Lampirkan foto'), findsNothing);
      expect(find.byTooltip('Hapus lampiran'), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    },
  );

  for (final (label, code, source) in [
    ('Kamera', 'camera_access_denied', 'kamera'),
    ('Galeri', 'photo_access_restricted', 'galeri'),
  ]) {
    testWidgets('shows Indonesian guidance for denied $source access', (
      tester,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      const picker = MethodChannel('plugins.flutter.io/image_picker');
      messenger.setMockMethodCallHandler(picker, (_) async {
        throw PlatformException(code: code, message: 'raw native error');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
      await _pumpChat(tester, _SendApi());
      await tester.tap(find.byTooltip('Lampirkan foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      expect(find.textContaining('Izin $source ditolak'), findsOneWidget);
      expect(find.textContaining('raw native error'), findsNothing);
      expect(find.byTooltip('Lampirkan foto'), findsOneWidget);
    });
  }

  testWidgets(
    'photo with caption is rendered locally and retry uses the same JPEG',
    (tester) async {
      final api = _SendApi();
      final first = Completer<ChatMessage>();
      api.sendOutcomes.add(first);
      final directory = await _mockPhotoPicker();
      await _pumpChat(tester, api);
      await _attachPhoto(tester, directory);
      await _sendText(tester, 'Bukti');

      expect(find.bySemanticsLabel('Foto pesan'), findsOneWidget);
      expect(find.text('Bukti'), findsOneWidget);
      expect(find.text('Mengirim'), findsOneWidget);
      final file = api.sentImages.single!;
      final sentBytes = file.readAsBytesSync();

      first.completeError(DioException(requestOptions: RequestOptions()));
      await tester.pumpAndSettle();
      expect(find.text('Gagal mengirim'), findsOneWidget);
      expect(find.textContaining('Periksa koneksi'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      final retry = Completer<ChatMessage>();
      api.sendOutcomes.add(retry);
      await tester.tap(find.text('Coba lagi'));
      await tester.pump();
      expect(api.sentImages.last!.path, file.path);
      expect(api.sentImages.last!.readAsBytesSync(), sentBytes);
      retry.complete(
        _serverMessage(
          'photo-server',
          'Bukti',
          imageUrl: _photoUrl,
          read: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('photo-server')), findsOneWidget);
      expect(find.text('Bukti'), findsOneWidget);
      expect(find.text('· terbaca'), findsOneWidget);
      expect(find.text('Mengirim'), findsNothing);
    },
  );

  testWidgets(
    'photo-only realtime echo reconciles the upload and ignores HTTP duplicates',
    (tester) async {
      final api = _SendApi();
      final response = Completer<ChatMessage>();
      api.sendOutcomes.add(response);
      final directory = await _mockPhotoPicker();
      final service = await _pumpChat(tester, api);
      await _attachPhoto(tester, directory);
      await tester.tap(_sendButton());
      await tester.pump();
      expect(find.text('Mengirim'), findsOneWidget);
      final sent = _serverMessage('photo-server', '', imageUrl: _photoUrl);

      service.addMessage(sent);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-server')), findsOneWidget);
      expect(find.bySemanticsLabel('Foto pesan'), findsNothing);
      expect(find.text('Mengirim'), findsNothing);
      expect(api.sentImages.single!.existsSync(), isTrue);

      response.complete(sent);
      service.addMessage(sent);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-server')), findsOneWidget);
    },
  );

  testWidgets(
    'photo retry reconciles a recent matching photo instead of uploading again',
    (tester) async {
      final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
      final directory = await _mockPhotoPicker();
      await _pumpChat(tester, api);
      await _attachPhoto(tester, directory);
      await _sendText(tester, 'Bukti');
      await tester.pumpAndSettle();

      final now = DateTime.now();
      api.latestOnRetry.addAll([
        _serverMessage(
          'text-server',
          'Bukti',
          createdAt: now.add(const Duration(seconds: 1)),
        ),
        _serverMessage(
          'photo-server',
          'Bukti',
          imageUrl: _photoUrl,
          createdAt: now,
        ),
      ]);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(api.sendCalls, 1);
      expect(find.byKey(const ValueKey('photo-server')), findsOneWidget);
      expect(find.text('Gagal mengirim'), findsNothing);
    },
  );

  testWidgets(
    'queued photos with equal captions keep an earlier failed attachment',
    (tester) async {
      final api = _SendApi();
      final first = Completer<ChatMessage>();
      final second = Completer<ChatMessage>();
      api.sendOutcomes.addAll([first, second]);
      final directory = await _mockPhotoPicker();
      final service = await _pumpChat(tester, api);
      await _attachPhoto(tester, directory);
      await tester.tap(_sendButton());
      await tester.pump();
      await _attachPhoto(tester, directory);
      await tester.tap(_sendButton());
      await tester.pump();
      await tester.pumpAndSettle();
      expect(api.sendCalls, 1);
      expect(find.text('Mengirim'), findsNWidgets(2));

      first.completeError(_sendFailure(500));
      await tester.pumpAndSettle();
      expect(api.sendCalls, 2);
      final sent = _serverMessage('photo-server', '', imageUrl: _photoUrl);
      service.addMessage(sent);
      second.complete(sent);
      await tester.pumpAndSettle();

      expect(find.text('Gagal mengirim'), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-server')), findsOneWidget);
      expect(api.sentImages.first!.existsSync(), isTrue);
      api.latestOnRetry.add(sent);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(api.sendCalls, 3);
      expect(api.sentImages.last!.path, api.sentImages.first!.path);
    },
  );

  testWidgets('photo validation shows a local message and keeps the composer', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(422));
    final directory = await _mockPhotoPicker();
    await _pumpChat(tester, api);
    await _attachPhoto(tester, directory);
    await tester.tap(_sendButton());
    await tester.pumpAndSettle();

    expect(find.textContaining('maksimal 2 MB'), findsOneWidget);
    expect(find.byTooltip('Lampirkan foto'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
    expect(find.text('Hapus'), findsOneWidget);
  });

  testWidgets(
    'read-only photo rejection shows existing banner and has no retry',
    (tester) async {
      final api = _SendApi()
        ..sendOutcomes.add(_sendFailure(422, reason: 'user_blocked'));
      final directory = await _mockPhotoPicker();
      await _pumpChat(tester, api);
      await _attachPhoto(tester, directory);
      await tester.tap(_sendButton());
      await tester.pumpAndSettle();

      expect(find.textContaining('Akunmu sedang dibatasi'), findsOneWidget);
      expect(find.byTooltip('Lampirkan foto'), findsNothing);
      expect(find.text('Coba lagi'), findsNothing);
      expect(find.text('Hapus'), findsOneWidget);
    },
  );

  testWidgets('send shows local message and clears input before HTTP returns', (
    tester,
  ) async {
    final api = _SendApi();
    final response = Completer<ChatMessage>();
    api.sendOutcomes.add(response);
    await _pumpChat(tester, api);

    await _sendText(tester, 'Pesan optimistis');

    expect(find.text('Pesan optimistis'), findsOneWidget);
    expect(find.text('Mengirim'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );

    response.complete(_serverMessage('server-1', 'Pesan optimistis'));
    await tester.pumpAndSettle();

    expect(find.text('Pesan optimistis'), findsOneWidget);
    expect(find.text('Mengirim'), findsNothing);
  });

  testWidgets('failed message stays visible and retry loads latest messages', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Pesan gagal');
    await tester.pumpAndSettle();

    expect(find.text('Pesan gagal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(api.getMessagesCalls, 2);
    expect(api.sendCalls, 2);
    expect(find.text('Pesan gagal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('retry reconciles an identical recent server message', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Sudah sampai');
    await tester.pumpAndSettle();
    api.latestOnRetry.add(_serverMessage('server-existing', 'Sudah sampai'));

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(api.sendCalls, 1);
    expect(find.text('Sudah sampai'), findsOneWidget);
    expect(find.text('Gagal mengirim'), findsNothing);
  });

  testWidgets(
    'event before HTTP response replaces the matching local message',
    (tester) async {
      final api = _SendApi();
      final response = Completer<ChatMessage>();
      api.sendOutcomes.add(response);
      final service = await _pumpChat(tester, api);
      await _sendText(tester, 'Satu pesan saja');
      expect(find.text('Mengirim'), findsOneWidget);

      final serverMessage = _serverMessage('server-event', 'Satu pesan saja');
      service.addMessage(serverMessage);
      await tester.pump();
      expect(find.text('Satu pesan saja'), findsOneWidget);
      expect(find.text('Mengirim'), findsNothing);

      response.complete(serverMessage);
      await tester.pumpAndSettle();
      expect(find.text('Satu pesan saja'), findsOneWidget);
    },
  );

  testWidgets('failed message can be deleted', (tester) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(500));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Hapus pesan gagal');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hapus'));
    await tester.pump();

    expect(find.text('Hapus pesan gagal'), findsNothing);
  });

  testWidgets('422 keeps message read-only without retry action', (
    tester,
  ) async {
    final api = _SendApi()
      ..sendOutcomes.add(_sendFailure(422, reason: 'claim_closed'));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Ditolak server');
    await tester.pumpAndSettle();

    expect(find.text('Ditolak server'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
    expect(find.text('Hapus'), findsOneWidget);
    expect(find.textContaining('claim telah ditolak'), findsOneWidget);
  });

  testWidgets('422 without a readonly reason keeps the composer and retry', (
    tester,
  ) async {
    final api = _SendApi()..sendOutcomes.add(_sendFailure(422));
    await _pumpChat(tester, api);
    await _sendText(tester, 'Pesan gagal divalidasi');
    await tester.pumpAndSettle();

    expect(find.text('Pesan gagal divalidasi'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);
  });
}
