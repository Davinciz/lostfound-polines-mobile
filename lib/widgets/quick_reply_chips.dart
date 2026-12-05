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

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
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
              _buildChip(context, i, disableAnimations),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChip(BuildContext context, int index, bool disableAnimations) {
    final template = templates[index];
    final delay = Duration(milliseconds: index * 35);
    final duration = delay + const Duration(milliseconds: 220);
    return TweenAnimationBuilder<double>(
      key: ValueKey((index, template)),
      tween: Tween(begin: 0, end: 1),
      duration: disableAnimations ? Duration.zero : duration,
      curve: Interval(
        delay.inMicroseconds / duration.inMicroseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
      builder: (_, value, child) {
        final progress = disableAnimations ? 1.0 : value;
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            // Keep the first chip's tap target in place from the first frame.
            offset: Offset(index == 0 ? 0 : 8 * (1 - progress), 0),
            child: child,
          ),
        );
      },
      child: ActionChip(
        label: Text(template),
        labelStyle: TextStyle(
          color: AppColors.of(context).text,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? AppColors.of(context).primarySoft
              : AppColors.of(context).surface,
        ),
        side: BorderSide(color: AppColors.of(context).border),
        shape: const StadiumBorder(),
        elevation: 0,
        pressElevation: 0,
        onPressed: () => onSelected(template),
      ),
    );
  }
}
