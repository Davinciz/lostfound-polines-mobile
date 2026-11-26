import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_http_client_adapter.dart';

void main() {
  test('markConversationRead patches the conversation read endpoint', () async {
    final api = ApiClient();
    api.dio.interceptors.clear();
    String? method;
    String? path;
    api.dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) {
      method = request.method;
      path = request.uri.path;
      handler.resolve(
        Response(
          requestOptions: request,
          statusCode: 200,
          data: {'marked': 2, 'read_at': '2026-11-24T08:30:00Z'},
        ),
      );
    });

    await api.markConversationRead('conversation-1');

    expect(method, 'PATCH');
    expect(path, '/api/conversations/conversation-1/read');
  });
}
