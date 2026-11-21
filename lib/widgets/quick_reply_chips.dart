import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

const List<String> kQuickReplyTemplates = <String>[
  'Barang ini warna dan mereknya apa?',
  'Ada ciri khusus yang hanya pemiliknya tahu?',
  'Isi atau kelengkapan barangnya apa saja?',
  'Kapan dan di mana terakhir kali kamu memakainya?',
  'Kondisi barangnya bagaimana (lecet, stiker, gantungan)?',
];

String composeQuickReply(String existing, String template) {
  if (existing.trim().isEmpty) {
    return template;
  }
  return '$existing\n$template';
}

void applyQuickReply(
  TextEditingController controller,
  FocusNode focusNode,
  String template,
) {
  final nextText = composeQuickReply(controller.text, template);
  controller.value = TextEditingValue(
    text: nextText,
    selection: TextSelection.collapsed(offset: nextText.length),
  );
  focusNode.requestFocus();
}

class QuickReplyChips extends StatelessWidget {
  const QuickReplyChips({
    super.key,
    required this.templates,
    required this.onSelected,
  });

  final List<String> templates;
  final void Function(String template) onSelected;

  @override
  Widget build(BuildContext context) {
    if (templates.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < templates.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              ActionChip(
                label: Text(templates[i]),
                labelStyle: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                color: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.pressed)
                      ? AppColors.primarySoft
                      : AppColors.surface,
                ),
                side: const BorderSide(color: AppColors.border),
                shape: const StadiumBorder(),
                elevation: 0,
                pressElevation: 0,
                onPressed: () => onSelected(templates[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
