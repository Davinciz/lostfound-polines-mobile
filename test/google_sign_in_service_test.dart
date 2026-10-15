import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/services/google_sign_in_service.dart';

void main() {
  group('GoogleSignInService', () {
    test('throws when serverClientId is empty', () {
      expect(() => GoogleSignInService(''), throwsA(isA<Exception>()));
    });

    test('accepts non-empty serverClientId', () {
      expect(
        () => GoogleSignInService(
          'test-web-client-id.apps.googleusercontent.com',
        ),
        returnsNormally,
      );
    });
  });
}
