class WhatsAppService {
  static const String _appScheme = 'whatsapp';
  static const String _appHost = 'applicati';

  /// Generate WhatsApp deep-link with pre-filled message
  /// https://wa.me/{phone}?text={encoded_message}
  static String generateChatLink(String phoneNumber, String message) {
    final encodedMessage = Uri.encodeComponent(message);
    return 'https://wa.me/$phoneNumber?text=$encodedMessage';
  }

  /// Generate WhatsApp link to send to found report owner
  static String generateClaimChatLink({
    required String ownerPhone,
    required String lostTitle,
    required String foundTitle,
  }) {
    final message = 'Halo! Saya mengajukan claim untuk barang "${lostTitle}" '
        'yang menurut saya cocok dengan "${foundTitle}" yang Anda temukan. '
        'Mohon konfirmasi apakah ini barang milik Anda.';
    return generateChatLink(ownerPhone, message);
  }

  /// Check if WhatsApp is installed
  static Future<bool> isWhatsAppInstalled() async {
    // This would be implemented with url_launcher's canLaunch
    return true; // Placeholder - actual check requires platform-specific code
  }
}
