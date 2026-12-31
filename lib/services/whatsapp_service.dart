import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/widgets.dart';

class WhatsAppService {
  static Future<void> openWhatsApp({
    required BuildContext context,
    required String phoneNumber,
    required String message,
  }) async {
    final encodedMessage = Uri.encodeComponent(message);
    final uri = Uri.parse('https://wa.me/$phoneNumber?text=$encodedMessage');
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppSnackBar.error(context, 'Tidak bisa membuka WhatsApp');
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackBar.error(context, 'Tidak bisa membuka WhatsApp');
      }
    }
  }
}
