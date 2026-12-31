import 'package:intl/intl.dart';

/// Waktu relatif berbahasa Indonesia, mis. "5 menit lalu".
///
/// Mengandalkan `initializeDateFormatting('id_ID')` yang sudah dipanggil di
/// main.dart. Untuk nilai >= 7 hari memakai tanggal ringkas (mis. "12 Okt 2026").
String timeAgo(DateTime time, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final local = time.toLocal();
  final diff = ref.difference(local);

  if (diff.isNegative) return 'Baru saja';
  if (diff.inSeconds < 60) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays == 1) return 'Kemarin';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';

  try {
    return DateFormat('d MMM y', 'id_ID').format(local);
  } catch (_) {
    return DateFormat('d MMM y').format(local);
  }
}

/// Tanggal absolut seragam: `dd MMM yyyy`, locale id_ID, waktu lokal.
///
/// [withTime] menambah `, HH:mm` untuk detail laporan yang butuh jam.
String formatDate(DateTime time, {bool withTime = false}) {
  final local = time.toLocal();
  final pattern = withTime ? 'dd MMM yyyy, HH:mm' : 'dd MMM yyyy';
  try {
    return DateFormat(pattern, 'id_ID').format(local);
  } catch (_) {
    return DateFormat(pattern).format(local);
  }
}

/// Pemisah tanggal untuk daftar pesan chat (Design.md §5.15).
String chatDateLabel(DateTime time, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final that = DateTime(time.year, time.month, time.day);
  final delta = today.difference(that).inDays;

  if (delta == 0) return 'Hari Ini';
  if (delta == 1) return 'Kemarin';
  try {
    return DateFormat('d MMMM y', 'id_ID').format(time);
  } catch (_) {
    return DateFormat('d MMMM y').format(time);
  }
}
