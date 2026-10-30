import 'package:dio/dio.dart';

/// Ekstrak pesan error dari DioException atau exception lain.
String apiErrorMessage(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map) {
      // Laravel validation errors: data['errors'] adalah Map<String, List>
      final errors = data['errors'];
      if (errors is Map) {
        for (final v in errors.values) {
          if (v is List && v.isNotEmpty) {
            return v.first.toString();
          }
        }
      }
      // Laravel message: data['message']
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return message;
      }
    }
    // Timeout/koneksi (tanpa response)
    if (e.response == null) {
      return 'Tidak bisa terhubung ke server. Periksa koneksi lalu coba lagi.';
    }
  }
  return 'Terjadi kesalahan. Silakan coba lagi.';
}
