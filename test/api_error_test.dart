import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/utils/api_error.dart';

void main() {
  group('apiErrorMessage', () {
    test('DioException dengan errors field mengembalikan pesan pertama', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          data: {
            'message': 'Validation failed',
            'errors': {
              'email': ['Email wajib diisi', 'Email tidak valid'],
              'password': ['Password minimal 8 karakter'],
            },
          },
        ),
      );
      expect(apiErrorMessage(e), 'Email wajib diisi');
    });

    test('DioException dengan message saja', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          data: {
            'message': 'Anda sudah memiliki claim aktif untuk laporan ini',
          },
        ),
      );
      expect(apiErrorMessage(e),
          'Anda sudah memiliki claim aktif untuk laporan ini');
    });

    test('DioException tanpa response (timeout)', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.connectionTimeout,
      );
      expect(apiErrorMessage(e),
          'Tidak bisa terhubung ke server. Periksa koneksi lalu coba lagi.');
    });

    test('Non-DioException fallback', () {
      final e = Exception('Something went wrong');
      expect(apiErrorMessage(e), 'Terjadi kesalahan. Silakan coba lagi.');
    });

    test('DioException dengan message kosong fallback', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          data: {'message': ''},
        ),
      );
      expect(apiErrorMessage(e), 'Terjadi kesalahan. Silakan coba lagi.');
    });
  });
}
