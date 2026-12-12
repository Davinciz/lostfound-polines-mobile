import 'package:campus_lostfound_mobile/utils/app_colors.dart';
import 'package:campus_lostfound_mobile/widgets/quick_reply_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestChatHost extends StatelessWidget {
  const _TestChatHost({
    required this.controller,
    required this.focusNode,
    required this.templates,
    required this.onSend,
    this.onSelected,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<String> templates;
  final VoidCallback onSend;
  final void Function(String template)? onSelected;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            QuickReplyChips(
              templates: templates,
              onSelected: (template) {
                onSelected?.call(template);
                applyQuickReply(controller, focusNode, template);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    maxLines: null,
                    onSubmitted: (_) => onSend(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: onSend,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  test(
    '1. kQuickReplyTemplates valid: non-kosong, <= 6, tanpa duplikat, tanpa kata terlarang',
    () {
      expect(kQuickReplyTemplates, isNotEmpty);
      expect(kQuickReplyTemplates.length, lessThanOrEqualTo(6));
      expect(kQuickReplyTemplates.length, 5);
      expect(kQuickReplyTemplates.toSet().length, kQuickReplyTemplates.length);

      final forbidden = RegExp(
        r'\b(foto|gambar|alasan|whatsapp|nim|role|blocked|email)\b',
        caseSensitive: false,
      );
      for (final template in kQuickReplyTemplates) {
        expect(template.trim(), isNotEmpty);
        expect(
          forbidden.hasMatch(template),
          isFalse,
          reason: 'Template "$template" mengandung kata terlarang',
        );
        expect(
          template.toLowerCase(),
          isNot(contains('foto')),
        );
        expect(
          template.toLowerCase(),
          isNot(contains('gambar')),
        );
        expect(
          template.toLowerCase(),
          isNot(contains('alasan')),
        );
      }
    },
  );

  test('2. composeQuickReply dengan existing kosong mengembalikan template', () {
    expect(composeQuickReply('', 'Tanya?'), 'Tanya?');
  });

  test(
    '3. composeQuickReply dengan existing hanya spasi/tab/newline mengembalikan template',
    () {
      expect(composeQuickReply('  \t\n ', 'Tanya?'), 'Tanya?');
    },
  );

  test(
    '4. composeQuickReply dengan existing berisi teks menggabungkan dengan newline',
    () {
      expect(composeQuickReply('Halo', 'Tanya?'), 'Halo\nTanya?');
    },
  );

  test(
    '5. composeQuickReply dengan existing berakhir newline tetap memakai pemisah newline',
    () {
      expect(composeQuickReply('Halo\n', 'Tanya?'), 'Halo\n\nTanya?');
    },
  );

  testWidgets(
    '6. QuickReplyChips merender seluruh template sebagai ActionChip dalam scroll horizontal',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuickReplyChips(
              templates: kQuickReplyTemplates,
              onSelected: (_) {},
            ),
          ),
        ),
      );

      for (final template in kQuickReplyTemplates) {
        expect(find.text(template), findsOneWidget);
      }

      final chips = tester.widgetList<ActionChip>(find.byType(ActionChip));
      expect(chips.length, kQuickReplyTemplates.length);
      for (final chip in chips) {
        expect(chip.labelStyle?.color, AppColors.text);
        expect(chip.side?.color, AppColors.border);
        expect(chip.color?.resolve(<WidgetState>{}), AppColors.surface);
        expect(
          chip.color?.resolve(<WidgetState>{WidgetState.pressed}),
          AppColors.primarySoft,
        );
      }

      final scrollView = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scrollView.scrollDirection, Axis.horizontal);
    },
  );

  testWidgets(
    '7. QuickReplyChips dengan daftar kosong merender SizedBox.shrink tanpa error',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuickReplyChips(
              templates: const <String>[],
              onSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(ActionChip), findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(tester.getSize(find.byType(QuickReplyChips)), Size.zero);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '8. Tap chip memanggil onSelected tepat satu kali dengan teks template yang benar',
    (tester) async {
      final selected = <String>[];
      var sendCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                QuickReplyChips(
                  templates: kQuickReplyTemplates,
                  onSelected: selected.add,
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () => sendCount++,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text(kQuickReplyTemplates.first));
      await tester.pump();
      expect(selected, <String>[kQuickReplyTemplates.first]);
      expect(sendCount, 0);

      final lastFinder = find.text(kQuickReplyTemplates.last);
      await tester.ensureVisible(lastFinder);
      await tester.pump();
      await tester.tap(lastFinder);
      await tester.pump();

      expect(
        selected,
        <String>[kQuickReplyTemplates.first, kQuickReplyTemplates.last],
      );
      expect(sendCount, 0);
    },
  );

  testWidgets(
    '9. Host nyata + applyQuickReply pada TextField kosong mengisi teks, kursor di akhir, fokus aktif, tanpa kirim',
    (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      var sendCount = 0;
      final selected = <String>[];
      final template = kQuickReplyTemplates.first;

      await tester.pumpWidget(
        _TestChatHost(
          controller: controller,
          focusNode: focusNode,
          templates: kQuickReplyTemplates,
          onSend: () => sendCount++,
          onSelected: selected.add,
        ),
      );

      expect(focusNode.hasFocus, isFalse);

      await tester.tap(find.text(template));
      await tester.pump();

      expect(selected, <String>[template]);
      expect(controller.text, template);
      expect(
        controller.selection,
        TextSelection.collapsed(offset: template.length),
      );
      expect(controller.selection.baseOffset, template.length);
      expect(focusNode.hasFocus, isTrue);
      expect(sendCount, 0);
    },
  );

  testWidgets(
    '10. Host nyata + applyQuickReply pada TextField berisi teks menambah di baris baru, kursor di akhir, fokus aktif, tanpa kirim',
    (tester) async {
      final controller = TextEditingController(text: 'Halo');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      var sendCount = 0;
      final selected = <String>[];
      final template = kQuickReplyTemplates.first;
      final expectedText = 'Halo\n$template';

      await tester.pumpWidget(
        _TestChatHost(
          controller: controller,
          focusNode: focusNode,
          templates: kQuickReplyTemplates,
          onSend: () => sendCount++,
          onSelected: selected.add,
        ),
      );

      expect(focusNode.hasFocus, isFalse);

      await tester.tap(find.text(template));
      await tester.pump();

      expect(selected, <String>[template]);
      expect(controller.text, expectedText);
      expect(
        controller.selection,
        TextSelection.collapsed(offset: expectedText.length),
      );
      expect(controller.selection.baseOffset, expectedText.length);
      expect(focusNode.hasFocus, isTrue);
      expect(sendCount, 0);
    },
  );

  testWidgets(
    '11. Host nyata + applyQuickReply dua chip beruntun menumpuk dua baris baru dengan kursor di akhir dan sendCount tetap 0',
    (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      var sendCount = 0;
      final t1 = kQuickReplyTemplates[0];
      final t2 = kQuickReplyTemplates[1];
      final expectedText = '$t1\n$t2';

      await tester.pumpWidget(
        _TestChatHost(
          controller: controller,
          focusNode: focusNode,
          templates: kQuickReplyTemplates,
          onSend: () => sendCount++,
        ),
      );

      await tester.tap(find.text(t1));
      await tester.pump();

      final secondFinder = find.text(t2);
      await tester.ensureVisible(secondFinder);
      await tester.pump();
      await tester.tap(secondFinder);
      await tester.pump();

      expect(controller.text, expectedText);
      expect(
        controller.selection,
        TextSelection.collapsed(offset: expectedText.length),
      );
      expect(controller.selection.baseOffset, expectedText.length);
      expect(focusNode.hasFocus, isTrue);
      expect(sendCount, 0);
    },
  );

  testWidgets(
    '12. QuickReplyChips aman tanpa overflow di lebar sempit (320px) dengan skala teks 1.6x',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final selected = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: QuickReplyChips(
              templates: kQuickReplyTemplates,
              onSelected: selected.add,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final firstChip = find.byType(ActionChip).first;
      await tester.tapAt(tester.getTopLeft(firstChip) + const Offset(24, 12));
      await tester.pump();
      expect(selected, <String>[kQuickReplyTemplates.first]);
      expect(tester.takeException(), isNull);
    },
  );
}
