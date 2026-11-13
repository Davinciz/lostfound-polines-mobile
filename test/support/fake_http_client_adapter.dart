import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef FakeRequestCallback = FutureOr<void> Function(
  RequestOptions request,
  FakeRequestHandler handler,
);

class FakeRequestHandler {
  Response<dynamic>? response;
  DioException? error;

  void resolve(Response<dynamic> value) => response = value;

  void reject(DioException value) => error = value;
}

class FakeHttpClientAdapter implements HttpClientAdapter {
  final FakeRequestCallback onRequest;

  FakeHttpClientAdapter(this.onRequest);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    final handler = FakeRequestHandler();
    await onRequest(options, handler);
    if (handler.error case final error?) throw error;
    final response = handler.response;
    if (response == null) {
      throw StateError(
        'Fake request was not resolved: ${options.method} ${options.path}',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(response.data),
      response.statusCode ?? 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
