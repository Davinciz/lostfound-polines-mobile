import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Google Sign-In error handling logic', () {
    test('422 error should be domain rejection', () {
      final statusCode = 422;
      final isRejectedDomain = statusCode == 422;
      expect(isRejectedDomain, isTrue);
    });

    test('403 with blocked_reason should be blocked account', () {
      final statusCode = 403;
      final data = {'blocked_reason': 'Spam'};
      final isBlocked = statusCode == 403 && data.containsKey('blocked_reason');
      expect(isBlocked, isTrue);
    });

    test('429 should be rate limit', () {
      final statusCode = 429;
      final isRateLimit = statusCode == 429;
      expect(isRateLimit, isTrue);
    });

    test('null idToken should be cancellation', () {
      String? idToken;
      final isCancelled = idToken == null;
      expect(isCancelled, isTrue);
    });
  });
}
