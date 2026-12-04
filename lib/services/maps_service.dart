import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/widgets.dart';

class MapsService {
  static Uri googleMapsUri({
    required double latitude,
    required double longitude,
  }) {
    return Uri.parse('https://maps.google.com/?q=$latitude,$longitude');
  }

  static Future<void> openGoogleMaps({
    required BuildContext context,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final launched = await launchUrl(
        googleMapsUri(latitude: latitude, longitude: longitude),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppSnackBar.error(context, 'Tidak bisa membuka Google Maps');
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackBar.error(context, 'Tidak bisa membuka Google Maps');
      }
    }
  }
}
