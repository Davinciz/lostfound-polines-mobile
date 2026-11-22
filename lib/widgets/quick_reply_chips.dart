import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

class QuickReplyChips extends StatelessWidget {
  const QuickReplyChips({super.key, required this.onSelected});

  final ValueChanged<String> onSelected;

  static const List<String> templates = [
    'Barang ini warna dan mereknya apa?',
    'Ada ciri khusus yang hanya pemiliknya tahu?',
    'Isi atau kelengkapan barangnya apa saja?',
    'Kapan dan di mana terakhir kali kamu memakainya?',
    'Kondisi barangnya bagaimana (lecet, stiker, gantungan)?',
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        scrollDirection: Axis.horizontal,
        itemCount: templates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final template = templates[index];
          return ActionChip(
            label: Text(template),
            onPressed: () => onSelected(template),
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.border),
            labelStyle: const TextStyle(color: AppColors.text),
          );
        },
      ),
    );
  }
}
