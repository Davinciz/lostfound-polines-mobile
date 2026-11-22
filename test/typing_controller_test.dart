import 'package:campus_lostfound_mobile/services/typing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    '1. Throttle pengirim: ketikan beruntun < 3 dtk hanya 1 true; lewat 3 dtk boleh true lagi',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onTextChanged('a');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(seconds: 1));
        controller.onTextChanged('ab');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(milliseconds: 1900));
        controller.onTextChanged('abc');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(milliseconds: 100));
        controller.onTextChanged('abcd');
        expect(sent, <bool>[true, true]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets('2. Timer diam 4 dtk mengirim tepat 1 false dan tidak lebih awal', (
    tester,
  ) async {
    final sent = <bool>[];
    final controller = TypingController(
      myUserId: 'me',
      sendTyping: (isTyping) async => sent.add(isTyping),
    );
    try {
      controller.onTextChanged('a');
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(milliseconds: 3900));
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(milliseconds: 100));
      expect(sent, <bool>[true, false]);

      await tester.pump(const Duration(seconds: 10));
      expect(sent, <bool>[true, false]);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('3. Ketikan baru menggeser timer diam 4 dtk', (tester) async {
    final sent = <bool>[];
    final controller = TypingController(
      myUserId: 'me',
      sendTyping: (isTyping) async => sent.add(isTyping),
    );
    try {
      controller.onTextChanged('a');
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(milliseconds: 2500));
      controller.onTextChanged('ab');
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(seconds: 2));
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(milliseconds: 1900));
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(milliseconds: 100));
      expect(sent, <bool>[true, false]);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('4. onTextChanged teks kosong/spasi bertindak seperti onCleared', (
    tester,
  ) async {
    final sent = <bool>[];
    final controller = TypingController(
      myUserId: 'me',
      sendTyping: (isTyping) async => sent.add(isTyping),
    );
    try {
      controller.onTextChanged('   ');
      expect(sent, isEmpty);

      controller.onTextChanged('a');
      expect(sent, <bool>[true]);

      controller.onTextChanged('  \n ');
      expect(sent, <bool>[true, false]);

      await tester.pump(const Duration(seconds: 10));
      expect(sent, <bool>[true, false]);
    } finally {
      controller.dispose();
    }
  });

  testWidgets(
    '5. onMessageSent mengirim false langsung 1 kali bila sebelumnya true, membatalkan timer, tanpa true tidak mengirim',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onMessageSent();
        expect(sent, isEmpty);

        controller.onTextChanged('halo');
        expect(sent, <bool>[true]);

        controller.onMessageSent();
        expect(sent, <bool>[true, false]);

        await tester.pump(const Duration(seconds: 10));
        expect(sent, <bool>[true, false]);

        controller.onMessageSent();
        expect(sent, <bool>[true, false]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '6. onCleared tanpa true sebelumnya tidak mengirim apa pun; setelah true mengirim false tepat 1 kali',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onCleared();
        expect(sent, isEmpty);

        controller.onTextChanged('halo');
        expect(sent, <bool>[true]);

        controller.onCleared();
        expect(sent, <bool>[true, false]);

        await tester.pump(const Duration(seconds: 10));
        expect(sent, <bool>[true, false]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '7. Penerima: onRemoteTyping(peer, true) menyalakan peerTyping dan kedaluwarsa tepat 5 dtk',
    (tester) async {
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (_) async {},
      );
      var notifications = 0;
      controller.peerTyping.addListener(() => notifications++);
      try {
        expect(controller.peerTyping.value, isFalse);

        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(milliseconds: 4900));
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 2);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '8. Penerima: onRemoteTyping(peer, true) berulang menggeser kedaluwarsa 5 dtk tanpa notifikasi duplikat',
    (tester) async {
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (_) async {},
      );
      var notifications = 0;
      controller.peerTyping.addListener(() => notifications++);
      try {
        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(seconds: 3));
        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(milliseconds: 4900));
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 2);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '9. Penerima: onRemoteTyping(peer, false) mematikan langsung, membatalkan timer, tanpa notifikasi bila sudah false',
    (tester) async {
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (_) async {},
      );
      var notifications = 0;
      controller.peerTyping.addListener(() => notifications++);
      try {
        controller.onRemoteTyping('peer', false);
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 0);

        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);
        expect(notifications, 1);

        await tester.pump(const Duration(seconds: 2));
        controller.onRemoteTyping('peer', false);
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 2);

        await tester.pump(const Duration(seconds: 10));
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 2);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets('10. Penerima mengabaikan event dari myUserId (true dan false)', (
    tester,
  ) async {
    final controller = TypingController(
      myUserId: 'me',
      sendTyping: (_) async {},
    );
    var notifications = 0;
    controller.peerTyping.addListener(() => notifications++);
    try {
      controller.onRemoteTyping('me', true);
      expect(controller.peerTyping.value, isFalse);
      expect(notifications, 0);

      controller.onRemoteTyping('peer', true);
      expect(controller.peerTyping.value, isTrue);
      expect(notifications, 1);

      controller.onRemoteTyping('me', false);
      expect(controller.peerTyping.value, isTrue);
      expect(notifications, 1);
    } finally {
      controller.dispose();
    }
  });

  testWidgets(
    '11. enabled = false sejak awal: tidak mengirim, tidak menyalakan status, tidak menjadwal timer',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
        enabled: false,
      );
      var notifications = 0;
      controller.peerTyping.addListener(() => notifications++);
      try {
        expect(controller.enabled, isFalse);

        controller.onTextChanged('a');
        controller.onMessageSent();
        controller.onCleared();
        controller.onRemoteTyping('peer', true);

        expect(sent, isEmpty);
        expect(controller.peerTyping.value, isFalse);
        expect(notifications, 0);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '12. Mengubah enabled ke false di tengah jalan mematikan status dan timer tanpa kirim; re-enable bekerja kembali',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onTextChanged('a');
        expect(sent, <bool>[true]);

        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);

        controller.enabled = false;
        expect(controller.enabled, isFalse);
        expect(controller.peerTyping.value, isFalse);

        await tester.pump(const Duration(seconds: 10));
        expect(sent, <bool>[true]);

        controller.onTextChanged('b');
        controller.onRemoteTyping('peer', true);
        expect(sent, <bool>[true]);
        expect(controller.peerTyping.value, isFalse);

        controller.enabled = true;
        expect(controller.enabled, isTrue);
        controller.onTextChanged('c');
        expect(sent, <bool>[true, true]);

        controller.onRemoteTyping('peer', true);
        expect(controller.peerTyping.value, isTrue);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '13. sendTyping melempar error sinkron dan asinkron didiamkan tanpa crash, pengiriman berikutnya tetap jalan',
    (tester) async {
      var mode = 'syncError';
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) {
          if (mode == 'syncError') {
            throw StateError('sync error');
          }
          if (mode == 'asyncError') {
            return Future<void>.error(Exception('async error'));
          }
          sent.add(isTyping);
          return Future<void>.value();
        },
      );
      try {
        controller.onTextChanged('a');
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(sent, isEmpty);

        mode = 'ok';
        await tester.pump(const Duration(seconds: 3));
        controller.onTextChanged('ab');
        await tester.pump();
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(seconds: 4));
        expect(sent, <bool>[true, false]);

        mode = 'asyncError';
        controller.onTextChanged('x');
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(sent, <bool>[true, false]);

        mode = 'ok';
        await tester.pump(const Duration(seconds: 3));
        controller.onTextChanged('xy');
        await tester.pump();
        expect(sent, <bool>[true, false, true]);

        controller.onMessageSent();
        await tester.pump();
        expect(sent, <bool>[true, false, true, false]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '14a. dispose membatalkan seluruh timer aktif tanpa ada pending timer tersisa',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: controller.peerTyping,
              builder: (_, typing, _) =>
                  Text(typing ? 'Mengetik...' : 'Diam'),
            ),
          ),
        ),
      );

      expect(find.text('Diam'), findsOneWidget);

      controller.onTextChanged('halo');
      controller.onRemoteTyping('peer', true);
      await tester.pump();

      expect(sent, <bool>[true]);
      expect(find.text('Mengetik...'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    '14b. Pemanggilan setelah dispose aman dan pump panjang tidak mengirim sinyal lagi',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );

      controller.onTextChanged('halo');
      controller.onRemoteTyping('peer', true);
      expect(sent, <bool>[true]);

      controller.dispose();

      await tester.pump(const Duration(seconds: 60));
      expect(sent, <bool>[true]);

      controller.onTextChanged('lanjutan');
      controller.onMessageSent();
      controller.onCleared();
      controller.onRemoteTyping('peer', true);
      controller.onRemoteTyping('peer', false);
      controller.enabled = false;
      controller.enabled = true;
      controller.dispose();

      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
      expect(sent, <bool>[true]);
    },
  );

  testWidgets(
    '15a. Clear tidak mereset throttle true untuk ketikan dalam kurang dari 3 detik',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onTextChanged('a');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(seconds: 1));
        controller.onCleared();
        expect(sent, <bool>[true, false]);

        await tester.pump(const Duration(seconds: 1));
        controller.onTextChanged('b');
        expect(sent, <bool>[true, false]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '15b. Clear mengizinkan true kembali setelah 3 detik sejak true terakhir',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onTextChanged('a');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(seconds: 1));
        controller.onCleared();
        expect(sent, <bool>[true, false]);

        await tester.pump(const Duration(seconds: 2));
        controller.onTextChanged('b');
        expect(sent, <bool>[true, false, true]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets(
    '15c. Send tidak mereset throttle true untuk ketikan dalam kurang dari 3 detik',
    (tester) async {
      final sent = <bool>[];
      final controller = TypingController(
        myUserId: 'me',
        sendTyping: (isTyping) async => sent.add(isTyping),
      );
      try {
        controller.onTextChanged('a');
        expect(sent, <bool>[true]);

        await tester.pump(const Duration(seconds: 1));
        controller.onMessageSent();
        expect(sent, <bool>[true, false]);

        await tester.pump(const Duration(seconds: 1));
        controller.onTextChanged('b');
        expect(sent, <bool>[true, false]);
      } finally {
        controller.dispose();
      }
    },
  );

  testWidgets('15d. Clear tidak diikuti false ganda setelah 4 detik', (
    tester,
  ) async {
    final sent = <bool>[];
    final controller = TypingController(
      myUserId: 'me',
      sendTyping: (isTyping) async => sent.add(isTyping),
    );
    try {
      controller.onTextChanged('a');
      expect(sent, <bool>[true]);

      await tester.pump(const Duration(seconds: 1));
      controller.onCleared();
      expect(sent, <bool>[true, false]);

      await tester.pump(const Duration(seconds: 4));
      expect(sent, <bool>[true, false]);
    } finally {
      controller.dispose();
    }
  });
}
