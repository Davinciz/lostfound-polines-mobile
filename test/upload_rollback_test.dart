import 'package:flutter_test/flutter_test.dart';
import 'package:campus_lostfound_mobile/services/upload_service.dart';

void main() {
  group('UploadService', () {
    test('PhotoUploadResult stores url and path', () {
      final result = PhotoUploadResult(
        url: 'http://example.com/photos/1.jpg',
        path: 'photos/1.jpg',
      );

      expect(result.url, 'http://example.com/photos/1.jpg');
      expect(result.path, 'photos/1.jpg');
    });
  });
}
