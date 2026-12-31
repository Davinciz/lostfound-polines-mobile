import 'package:dio/dio.dart';

bool isNetworkError(Object e) =>
    e is DioException &&
    e.response == null &&
    const {
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    }.contains(e.type);

/// Ekstrak pesan error dari DioException atau exception lain.
String apiErrorMessage(Object e) {
  if (e is DioException) {
    final status = e.response?.statusCode;
    if (status == 403) {
      return 'Kamu tidak memiliki izin untuk melakukan aksi ini.';
    }
    final data = e.response?.data;
    if (data is Map) {
      // Laravel validation errors: data['errors'] adalah Map<String, List>
      final errors = data['errors'];
      if (errors is Map) {
        for (final v in errors.values) {
          if (v is List && v.isNotEmpty) {
            return _indonesianError(v.first.toString(), status);
          }
        }
      }
      // Laravel message: data['message']
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return _indonesianError(message, status);
      }
    }
    // Timeout/koneksi (tanpa response)
    if (e.response == null) {
      return 'Tidak bisa terhubung ke server. Periksa koneksi lalu coba lagi.';
    }
  }
  return 'Terjadi kesalahan. Silakan coba lagi.';
}

String _indonesianError(String message, int? status) {
  const translations = {
    'Claim is not pending and cannot be accepted':
        'Claim sudah tidak menunggu verifikasi dan tidak dapat disetujui.',
    'Claim is not pending and cannot be rejected':
        'Claim sudah tidak menunggu verifikasi dan tidak dapat ditolak.',
    'Claim can only be withdrawn when it is pending or accepted': 'Claim hanya dapat dibatalkan saat menunggu verifikasi atau sudah disetujui.',
    'Found report is already claimed, returned, or closed. Cannot accept another claim for it.': 'Laporan temuan sudah diklaim, dikembalikan, atau ditutup. Claim tidak dapat disetujui.',
    'Lost report is no longer pending. Cannot accept this claim.':
        'Laporan hilang sudah tidak tersedia. Claim tidak dapat disetujui.',
    'Claim harus berstatus accepted':
        'Claim harus disetujui sebelum serah terima.',
  };
  if (translations.containsKey(message)) return translations[message]!;
  if (status == 422) {
    final lower = message.toLowerCase();
    if (lower.contains('reason') && lower.contains('required')) {
      return 'Alasan wajib diisi.';
    }
    if (lower.contains('proof photo') || lower.contains('proof_photo')) {
      if (lower.contains('required')) {
        return 'Foto bukti belum diterima server. Pilih foto lalu coba kirim kembali.';
      }
      if (lower.contains('failed to upload')) {
        return 'Foto bukti gagal diunggah. Coba kirim kembali.';
      }
      if (lower.contains('greater than') || lower.contains('too large')) {
        return 'Ukuran foto bukti maksimal 5 MB.';
      }
      if (lower.contains('image') || lower.contains('file of type')) {
        return 'Foto bukti harus berupa gambar JPG, JPEG, PNG, atau WebP.';
      }
      return 'Foto bukti tidak dapat diproses. Pilih foto lain lalu coba lagi.';
    }
    if (lower.startsWith('the ') || lower == 'the given data was invalid.') {
      return 'Data tidak valid. Periksa isian lalu coba lagi.';
    }
  }
  return message;
}
