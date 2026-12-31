import 'dart:convert';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('transfer sends photo over HTTP as POST with PATCH override', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final directory = await Directory.systemTemp.createTemp('claim-http-test-');
    final api = ApiClient();
    api.dio.interceptors.clear();
    api.dio.options.baseUrl = 'http://127.0.0.1:${server.port}';
    try {
      final photoBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jX1sAAAAASUVORK5CYII=',
      );
      final file = await File('${directory.path}/proof.png')
          .writeAsBytes(photoBytes);
      final incoming = server.first.timeout(const Duration(seconds: 10));
      final transfer = api.markTransferred('one', file);
      final request = await incoming;
      final bytes = await request.fold<List<int>>([], (body, chunk) {
        body.addAll(chunk);
        return body;
      });
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'id': 'one', 'status': 'returned'}));
      await request.response.close();
      final result = await transfer;

      expect(result.status, ClaimStatus.returned);
      expect(request.method, 'POST');
      expect(request.uri.path, '/claims/one/mark-transferred');
      expect(request.headers.contentType?.mimeType, 'multipart/form-data');
      final boundary = request.headers.contentType?.parameters['boundary'];
      expect(boundary, isNotEmpty);
      final body = latin1.decode(bytes);
      expect(body, contains('--$boundary'));
      expect(body, contains('name="_method"\r\n\r\nPATCH\r\n'));
      expect('filename='.allMatches(body), hasLength(1));
      expect(body, contains('name="proof_photo"; filename="proof.png"'));
      expect(body, contains(latin1.decode(photoBytes)));
    } finally {
      api.dio.close(force: true);
      await server.close(force: true);
      await directory.delete(recursive: true);
    }
  });
}
