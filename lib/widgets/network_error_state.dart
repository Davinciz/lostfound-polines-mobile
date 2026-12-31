import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

class NetworkErrorState extends StatelessWidget {
  const NetworkErrorState({
    super.key,
    required this.onRetry,
    this.compact = false,
  });

  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      'Tidak ada koneksi internet',
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppColors.of(context).text,
        fontWeight: FontWeight.w600,
      ),
    );
    final message = Text(
      'Periksa jaringanmu lalu coba lagi.',
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: AppColors.of(context).textSecondary),
    );
    final retryButton = FilledButton(
      onPressed: onRetry,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accentYellow,
        foregroundColor: AppColors.onAccent,
      ),
      child: const Text('Coba Lagi'),
    );

    if (compact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.of(context).primarySoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.accentYellow),
        ),
        child: Row(
          children: [
            Icon(Icons.wifi_off, color: AppColors.of(context).primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, message],
              ),
            ),
            const SizedBox(width: 8),
            retryButton,
          ],
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.of(context).primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off,
                color: AppColors.of(context).primary,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            title,
            const SizedBox(height: 8),
            message,
            const SizedBox(height: 20),
            retryButton,
          ],
        ),
      ),
    );
  }
}
