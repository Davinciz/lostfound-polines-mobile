import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/chat_message.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/chat/chat_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:campus_lostfound_mobile/widgets/chat_report_reference.dart';
import 'package:campus_lostfound_mobile/widgets/claim_actions.dart';
import 'package:campus_lostfound_mobile/widgets/quick_reply_chips.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

const _conversation = 'conversation-one';
const _channelName = 'private-conversation.$_conversation';
const _timestamp = '2026-11-26T07:00:00Z';
const _codec = StandardMethodCodec();

Map<String, dynamic> _message(
  String id, {
  String sender = 'receiver',
  String? readAt,
  String text = 'Pesan',
}) => {
  'id': id,
  'conversation_id': _conversation,
  'sender_id': sender,
  'message': text,
  'created_at': _timestamp,
  'updated_at': _timestamp,
  'read_at': readAt,
};

Map<String, dynamic> _receipt(String id, {String reader = 'claimant'}) => {
  'conversation_id': _conversation,
  'reader_id': reader,
  'message_ids': [id],
  'read_at': _timestamp,
};

Claim _claim({String status = 'pending'}) => Claim.fromJson({
  'id': 'claim-1',
  'status': status,
  'claimant_id': 'claimant',
  'found_report': {'id': 'report-1', 'reporter_id': 'receiver'},
});

class _Api extends ApiClient {
  Future<Claim> claim = Future.value(_claim());
  final messageRequests = <Future<List<ChatMessage>>>[];
  final sendRequests = <Future<ChatMessage> Function()>[];
  final patches = <Completer<void>>[];
  final calls = <String>[];
  bool holdPatches = false;
  int unread = 2;

  @override
  Future<Claim> getClaim(String id) => claim;

  @override
  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async {
    calls.add('messages $limit');
    return messageRequests.isEmpty ? [] : messageRequests.removeAt(0);
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    String message, {
    File? image,
  }) async {
    calls.add('post $message');
    if (sendRequests.isNotEmpty) return sendRequests.removeAt(0)();
    return ChatMessage.fromJson(_message('sent', text: message));
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    calls.add('patch $conversationId');
    if (holdPatches) {
      final patch = Completer<void>();
      patches.add(patch);
      await patch.future;
    }
    unread = 0;
  }

  Future<List<Conversation>> loadConversations() async {
    calls.add('badge $unread');
    return [
      Conversation.fromJson({'id': _conversation, 'unread_count': unread}),
    ];
  }
}

class _PusherHarness {
  final plugin = PusherChannelsFlutter.getInstance();
  final calls = <MethodCall>[];
  Completer<void>? subscribeGate;
  bool triggerFails = false;

  void install(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(plugin.methodChannel, (call) async {
      calls.add(call);
      if (call.method == 'subscribe') await subscribeGate?.future;
      if (call.method == 'trigger' && triggerFails) {
        throw PlatformException(code: 'client-events-disabled');
      }
      return null;
    });
  }

  Iterable<MethodCall> methods(String name) =>
      calls.where((call) => call.method == name);

  List<Map<String, dynamic>> typingPayloads() => methods('trigger').map((call) {
    expect(call.arguments['channelName'], _channelName);
    expect(call.arguments['eventName'], 'client-typing');
    return jsonDecode(call.arguments['data'] as String) as Map<String, dynamic>;
  }).toList();

  Future<void> event(
    WidgetTester tester,
    String name,
    Object data, {
    String channel = _channelName,
  }) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    plugin.methodChannel.name,
    _codec.encodeMethodCall(
      MethodCall('onEvent', {
        'channelName': channel,
        'eventName': name,
        'data': data,
      }),
    ),
    (_) {},
  );

  Future<void> typing(
    WidgetTester tester,
    String userId,
    bool isTyping, {
    String channel = _channelName,
  }) => event(
    tester,
    'client-typing',
    jsonEncode({'user_id': userId, 'is_typing': isTyping}),
    channel: channel,
  );

  Future<void> reconnect(WidgetTester tester) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        plugin.methodChannel.name,
        _codec.encodeMethodCall(
          const MethodCall('onConnectionStateChange', {
            'currentState': 'CONNECTED',
            'previousState': 'RECONNECTING',
          }),
        ),
        (_) {},
      );

  Future<void> acknowledge(WidgetTester tester) =>
      event(tester, 'pusher:subscription_succeeded', '{}');
}

class _Fixture {
  _Fixture(this.api, this.pusher)
    : chat = ChatService(api, pusherKey: 'fixture', pusherCluster: 'fixture'),
      badge = UnreadBadgeNotifier(
        loadConversations: api.loadConversations,
        isSessionActive: () => true,
      );

  final _Api api;
  final _PusherHarness pusher;
  final ChatService chat;
  final UnreadBadgeNotifier badge;
  final navigator = GlobalKey<NavigatorState>();

  Future<void> open(
    WidgetTester tester, {
    String user = 'receiver',
    String other = 'claimant',
    bool canSend = true,
    bool withClaim = false,
    ConversationReport? reportContext,
    bool acknowledgeSubscription = true,
  }) async {
    pusher.install(tester);
    await chat.ensureInitialized();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          Provider<ChatService>.value(value: chat),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: badge),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(api)..updateUser(User(id: user)),
          ),
        ],
        child: MaterialApp(navigatorKey: navigator, home: const Scaffold()),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => ChatScreen(
            conversationId: _conversation,
            otherUser: User(id: other, name: 'Lawan chat'),
            claimId: withClaim ? 'claim-1' : null,
            reportContext: reportContext,
            canSend: canSend,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    if (acknowledgeSubscription && pusher.subscribeGate == null) {
      await pusher.acknowledge(tester);
    }
    addTearDown(() async {
      await chat.dispose();
      badge.dispose();
    });
  }

  Future<void> pop(WidgetTester tester) async {
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump();
  }
}

final _composer = find.byType(TextField);
final _typingLabel = find.text('mengetik...');
final _chips = find.byType(QuickReplyChips);

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(_composer, text);
  await tester.pump();
  await tester.tap(find.byIcon(Icons.send));
  await tester.pump();
}

DioException _rejected(int status, {String? reason}) {
  final request = RequestOptions(
    path: '/conversations/$_conversation/messages',
  );
  return DioException(
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: status,
      data: {'reason': reason},
    ),
  );
}

void main() {
  testWidgets('chat keeps messages visible with a long draft and keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final title = List.filled(20, 'Judul laporan').join(' ');
    final location = List.filled(20, 'Lokasi barang').join(' ');
    final api = _Api()
      ..messageRequests.add(
        Future.value([
          ChatMessage.fromJson(
            _message('visible', text: 'Pesan tetap terlihat'),
          ),
        ]),
      );
    await _Fixture(api, _PusherHarness()).open(
      tester,
      withClaim: true,
      reportContext: ConversationReport(
        id: 'report-1',
        isLost: false,
        title: title,
        location: location,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ClaimActions), findsOneWidget);
    expect(tester.widget<Text>(find.text(title)).maxLines, 2);
    expect(tester.widget<Text>(find.text(location)).maxLines, 1);

    final previousHook = debugOnRebuildDirtyWidget;
    addTearDown(() => debugOnRebuildDirtyWidget = previousHook);
    var chatBuilds = 0;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      previousHook?.call(element, builtOnce);
      if (element.widget is ChatScreen) chatBuilds++;
    };
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    final draft = List.filled(35, 'Draft chat yang panjang').join('\n');
    await tester.enterText(_composer, draft);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ClaimActions), findsNothing);
    expect(find.byType(ChatReportReferenceCard), findsNothing);
    final messages = find.byType(ListView);
    final message = find.text('Pesan tetap terlihat');
    expect(tester.getSize(messages).height, greaterThan(60));
    expect(
      tester.getRect(messages).contains(tester.getCenter(message)),
      isTrue,
    );
    expect(tester.getBottomLeft(_composer).dy, lessThanOrEqualTo(500));
    expect(tester.widget<TextField>(_composer).controller!.text, draft);

    chatBuilds = 0;
    for (final inset in [290.0, 295.0, 300.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump();
    }
    expect(chatBuilds, 0);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(ChatReportReferenceCard), findsOneWidget);
    expect(find.byType(ClaimActions), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing send requires subscription acknowledgment', (
    tester,
  ) async {
    final pusher = _PusherHarness();
    final fixture = _Fixture(_Api(), pusher);
    await fixture.open(tester, acknowledgeSubscription: false);
    await tester.enterText(_composer, 'Belum subscribe');
    await tester.pump();
    expect(pusher.methods('trigger'), isEmpty);
    await pusher.acknowledge(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.enterText(_composer, 'Sudah subscribe');
    await tester.pump();
    expect(pusher.typingPayloads(), [
      {'user_id': 'receiver', 'is_typing': true},
    ]);
  });

  testWidgets(
    'pending receiver sees chips after claim load and can append without POST',
    (tester) async {
      final claim = Completer<Claim>();
      final api = _Api()..claim = claim.future;
      final fixture = _Fixture(api, _PusherHarness());
      await fixture.open(tester, withClaim: true);
      expect(_chips, findsNothing);
      claim.complete(_claim());
      await tester.pump();

      final scroll = find.descendant(
        of: _chips,
        matching: find.byType(SingleChildScrollView),
      );
      expect(
        tester.widget<SingleChildScrollView>(scroll).scrollDirection,
        Axis.horizontal,
      );
      expect(
        tester.getBottomLeft(_chips).dy,
        lessThan(tester.getTopLeft(_composer).dy),
      );
      final first = find.text(kQuickReplyTemplates.first);
      await tester.tap(first);
      await tester.pump();
      final input = tester.widget<TextField>(_composer);
      expect(input.controller!.text, kQuickReplyTemplates.first);
      expect(input.focusNode!.hasFocus, isTrue);
      expect(_chips, findsOneWidget);
      await tester.tap(
        find.widgetWithText(ActionChip, kQuickReplyTemplates.first),
      );
      await tester.pump();
      final draft =
          '${kQuickReplyTemplates.first}\n${kQuickReplyTemplates.first}';
      expect(input.controller!.text, draft);
      expect(
        input.controller!.selection,
        TextSelection.collapsed(offset: draft.length),
      );
      expect(api.calls.where((call) => call.startsWith('post ')), isEmpty);
    },
  );

  for (final scenario in [
    (user: 'claimant', other: 'receiver', status: 'pending', writable: true),
    (user: 'outsider', other: 'claimant', status: 'pending', writable: true),
    (user: 'receiver', other: 'outsider', status: 'pending', writable: true),
    (user: 'receiver', other: 'claimant', status: 'accepted', writable: true),
    (user: 'receiver', other: 'claimant', status: 'pending', writable: false),
    (user: 'receiver', other: 'claimant', status: 'rejected', writable: true),
  ]) {
    testWidgets('chips hidden for $scenario', (tester) async {
      final api = _Api()..claim = Future.value(_claim(status: scenario.status));
      await _Fixture(api, _PusherHarness()).open(
        tester,
        user: scenario.user,
        other: scenario.other,
        canSend: scenario.writable,
        withClaim: true,
      );
      expect(_chips, findsNothing);
    });
  }

  testWidgets(
    'typing triggers JSON, throttles, and clears on idle, draft clear and send',
    (tester) async {
      final pusher = _PusherHarness();
      final fixture = _Fixture(_Api(), pusher);
      await fixture.open(tester);

      await tester.enterText(_composer, 'A');
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.enterText(_composer, 'AB');
      await tester.pump();
      expect(pusher.typingPayloads(), [
        {'user_id': 'receiver', 'is_typing': true},
      ]);
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(_composer, 'ABC');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3999));
      expect(pusher.typingPayloads().length, 2);
      await tester.pump(const Duration(milliseconds: 1));

      await tester.enterText(_composer, 'D');
      await tester.pump();
      await tester.enterText(_composer, '');
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      pusher.triggerFails = true;
      await _send(tester, 'E');
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
      expect(pusher.typingPayloads().map((payload) => payload['is_typing']), [
        true,
        true,
        false,
        true,
        false,
        true,
        false,
      ]);
    },
  );

  testWidgets('typing accepts only current peer and resets expiry on updates', (
    tester,
  ) async {
    final pusher = _PusherHarness();
    final fixture = _Fixture(_Api(), pusher);
    await fixture.open(tester);
    final otherOwner = Object();
    await fixture.chat.subscribe('another', owner: otherOwner);
    await pusher.typing(
      tester,
      'claimant',
      true,
      channel: 'private-conversation.another',
    );
    await pusher.typing(tester, 'receiver', true);
    await pusher.typing(tester, 'outsider', true);
    await pusher.event(
      tester,
      'client-typing',
      '{"user_id":"claimant","is_typing":"true"}',
    );
    await pusher.typing(
      tester,
      'claimant',
      true,
      channel: 'conversation.$_conversation',
    );
    await tester.pump();
    expect(_typingLabel, findsNothing);
    await pusher.typing(tester, 'claimant', true);
    await tester.pump();
    expect(_typingLabel, findsOneWidget);
    expect(
      tester.getTopLeft(_typingLabel).dy,
      greaterThan(tester.getTopLeft(find.text('Lawan chat')).dy),
    );
    await tester.pump(const Duration(seconds: 4));
    await pusher.typing(tester, 'claimant', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4999));
    expect(_typingLabel, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(_typingLabel, findsNothing);
    await pusher.typing(tester, 'claimant', true);
    await tester.pump();
    await pusher.typing(tester, 'claimant', false);
    await tester.pumpAndSettle();
    expect(_typingLabel, findsNothing);
    await fixture.chat.unsubscribe('another', owner: otherOwner);
  });

  testWidgets(
    '422 hides typing and retry, including retry awaiting duplicate lookup',
    (tester) async {
      final pusher = _PusherHarness();
      final api = _Api();
      final fixture = _Fixture(api, pusher);
      await fixture.open(tester, withClaim: true);
      api.sendRequests.addAll([
        () async => throw _rejected(500),
        () async => throw _rejected(422, reason: 'user_blocked'),
      ]);
      await _send(tester, 'Gagal');
      final retry = tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Coba lagi'))
          .onPressed!;
      final lookup = Completer<List<ChatMessage>>();
      api.messageRequests.add(lookup.future);
      retry();
      await pusher.typing(tester, 'claimant', true);
      await tester.pump();
      expect(_typingLabel, findsOneWidget);
      await _send(tester, 'Memicu guard');
      expect(_typingLabel, findsNothing);
      expect(_chips, findsNothing);
      expect(_composer, findsNothing);
      lookup.complete([]);
      await tester.pump();
      expect(find.text('Gagal mengirim'), findsNWidgets(2));
      expect(find.text('Coba lagi'), findsNothing);
      final before = List<String>.of(api.calls);
      retry();
      await pusher.typing(tester, 'claimant', true);
      await tester.pump();
      expect(api.calls, before);
      expect(api.calls.where((call) => call.startsWith('post ')), [
        'post Gagal',
        'post Memicu guard',
      ]);
      expect(_typingLabel, findsNothing);
    },
  );

  testWidgets(
    'pop before subscribe resolves skips loading and releases only this owner',
    (tester) async {
      final pusher = _PusherHarness()..subscribeGate = Completer<void>();
      final api = _Api();
      final fixture = _Fixture(api, pusher);
      await fixture.open(tester);
      expect(pusher.methods('subscribe'), hasLength(1));
      await fixture.pop(tester);
      final otherOwner = Object();
      final sameChannel = fixture.chat.subscribe(
        _conversation,
        owner: otherOwner,
      );
      pusher.subscribeGate!.complete();
      await sameChannel;
      await tester.pump();
      expect(pusher.methods('unsubscribe'), isEmpty);
      expect(api.calls, isEmpty);
      expect(tester.takeException(), isNull);
      await fixture.chat.unsubscribe(_conversation, owner: otherOwner);
      expect(pusher.methods('unsubscribe'), hasLength(1));
    },
  );

  testWidgets(
    'receipt before message survives echo, HTTP response and reconnect snapshot',
    (tester) async {
      final pusher = _PusherHarness();
      final api = _Api();
      final fixture = _Fixture(api, pusher);
      await fixture.open(tester);
      final response = Completer<ChatMessage>();
      api.sendRequests.add(() => response.future);
      await _send(tester, 'Pesan optimistis');
      final stored = _message('server', text: 'Pesan optimistis');
      await pusher.event(tester, 'MessageRead', jsonEncode(_receipt('server')));
      await pusher.event(tester, 'MessageSent', jsonEncode(stored));
      await tester.pump();
      expect(find.text('· terbaca'), findsOneWidget);
      response.complete(ChatMessage.fromJson(stored));
      await pusher.event(tester, 'MessageSent', jsonEncode(stored));
      await tester.pump();
      expect(find.text('· terbaca'), findsOneWidget);
      expect(find.text('Pesan optimistis'), findsOneWidget);

      final missed = _message('missed', text: 'Status dari resync');
      await pusher.event(tester, 'MessageSent', jsonEncode(missed));
      await pusher.event(
        tester,
        'MessageRead',
        jsonEncode(_receipt('missed', reader: 'receiver')),
      );
      await tester.pump();
      expect(find.text('· terbaca'), findsOneWidget);
      api.messageRequests.add(
        Future.value([
          ChatMessage.fromJson(stored),
          ChatMessage.fromJson({...missed, 'read_at': _timestamp}),
        ]),
      );
      await pusher.reconnect(tester);
      await tester.pump();
      expect(api.calls, contains('messages 30'));
      expect(find.text('· terbaca'), findsNWidgets(2));
    },
  );

  testWidgets(
    'quick pop flushes debounce and refreshes badge on successful PATCH',
    (tester) async {
      final api = _Api()..holdPatches = true;
      final fixture = _Fixture(api, _PusherHarness());
      await fixture.open(tester);
      await fixture.badge.refresh();
      expect(fixture.badge.count, 2);
      expect(api.patches, isEmpty);
      await fixture.pop(tester);
      expect(api.patches, hasLength(1));
      expect(fixture.badge.count, 2);
      api.patches.single.complete();
      await tester.pump();
      expect(fixture.badge.count, 0);
      expect(api.calls, [
        'messages 50',
        'badge 2',
        'patch $_conversation',
        'badge 0',
      ]);
    },
  );

  testWidgets(
    'pop serializes queued read behind a pending PATCH and stops timers',
    (tester) async {
      final pusher = _PusherHarness();
      final api = _Api()..holdPatches = true;
      final fixture = _Fixture(api, pusher);
      await fixture.open(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(api.patches, hasLength(1));
      await pusher.event(
        tester,
        'MessageSent',
        jsonEncode(_message('inbound', sender: 'claimant')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await pusher.typing(tester, 'claimant', true);
      await tester.enterText(_composer, 'Pending typing');
      await tester.pump();
      await fixture.pop(tester);
      expect(api.patches, hasLength(1));
      await fixture.badge.refresh();
      expect(fixture.badge.count, 2);
      api.patches.first.completeError(StateError('PATCH failed'));
      await tester.pump();
      expect(api.patches, hasLength(2));
      expect(fixture.badge.count, 2);
      api.patches.last.complete();
      await tester.pump(const Duration(seconds: 6));
      expect(fixture.badge.count, 0);
      expect(api.patches, hasLength(2));
      expect(api.calls.where((call) => call.startsWith('badge ')), [
        'badge 2',
        'badge 0',
      ]);
      expect(pusher.typingPayloads().map((payload) => payload['is_typing']), [
        true,
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
