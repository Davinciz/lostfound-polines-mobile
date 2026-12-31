import 'package:campus_lostfound_mobile/utils/api_error.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isNetworkError', () {
    for (final type in [
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      test('$type tanpa response', () {
        expect(
          isNetworkError(
            DioException(requestOptions: RequestOptions(), type: type),
          ),
          isTrue,
        );
      });
    }

    for (final status in [500, 404]) {
      test('false untuk badResponse $status', () {
        expect(
          isNetworkError(
            DioException(
              requestOptions: RequestOptions(),
              response: Response(
                requestOptions: RequestOptions(),
                statusCode: status,
              ),
              type: DioExceptionType.badResponse,
            ),
          ),
          isFalse,
        );
      });
    }

    test('false untuk exception non-Dio', () {
      expect(isNetworkError(Exception('offline')), isFalse);
    });
  });

  test('pesan koneksi berbeda dari pesan server', () {
    final connectionError = DioException(
      requestOptions: RequestOptions(),
      type: DioExceptionType.connectionError,
    );
    final serverError = DioException(
      requestOptions: RequestOptions(),
      response: Response(
        requestOptions: RequestOptions(),
        statusCode: 500,
        data: {'message': 'Server sedang bermasalah.'},
      ),
      type: DioExceptionType.badResponse,
    );

    expect(
      apiErrorMessage(connectionError),
      isNot(apiErrorMessage(serverError)),
    );
  });
}
