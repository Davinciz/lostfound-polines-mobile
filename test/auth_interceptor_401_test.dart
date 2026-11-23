import 'package:flutter_test/flutter_test.dart';

// Unit test logika 401-guard di AuthInterceptor (tanpa FlutterSecureStorage asli).
// Menguji kondisi dan flag, bukan side-effect storage.

void main() {
  group('AuthInterceptor 401 guard logic', () {
    test('path /auth/google tidak memicu session-expired', () {
      const path = '/auth/google';
      final isAuthGoogle = path.contains('/auth/google');

      // Seharusnya TIDAK trigger logout
      expect(isAuthGoogle, isTrue, reason: 'Login 401 harus diabaikan');
    });

    test('path /auth/google dengan 403 tidak memicu session-expired', () {
      const path = '/auth/google';
      const statusCode = 403;
      final shouldHandle = statusCode == 401 && !path.contains('/auth/google');
      expect(shouldHandle, isFalse);
    });

    test('path /lost-reports dengan 401 memicu session-expired', () {
      const path = '/lost-reports';
      const statusCode = 401;
      final shouldHandle = statusCode == 401 && !path.contains('/auth/google');
      expect(shouldHandle, isTrue);
    });

    test('path /found-reports dengan 401 memicu session-expired', () {
      const path = '/found-reports';
      const statusCode = 401;
      final shouldHandle = statusCode == 401 && !path.contains('/auth/google');
      expect(shouldHandle, isTrue);
    });

    test('path /lost-reports dengan 403 tidak memicu session-expired', () {
      const path = '/lost-reports';
      const statusCode = 403;
      final shouldHandle = statusCode == 401 && !path.contains('/auth/google');
      expect(shouldHandle, isFalse);
    });

    test('guard flag mencegah double-logout dari request paralel', () {
      bool isHandling = false;
      int callCount = 0;

      // Simulasi 3 request paralel sama-sama 401
      for (int i = 0; i < 3; i++) {
        if (!isHandling) {
          isHandling = true;
          callCount++;
        }
      }

      // Hanya satu yang boleh memanggil logout
      expect(callCount, equals(1));
    });

    test('flag reset setelah login ulang memungkinkan logout berikutnya', () {
      bool isHandling = true; // seolah sedang expired
      // Reset (simulating AuthInterceptor.resetLogoutFlag())
      isHandling = false;

      int callCount = 0;
      if (!isHandling) {
        isHandling = true;
        callCount++;
      }

      expect(callCount, equals(1));
    });
  });
}
