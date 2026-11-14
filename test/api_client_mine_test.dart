import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';

import 'support/fake_http_client_adapter.dart';

const _secureStorageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ApiClient apiClient;
  late List<RequestOptions> requests;

  setUp(() {
    requests = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, (call) async => null);
    apiClient = ApiClient()
      ..dio.httpClientAdapter = FakeHttpClientAdapter((request, handler) async {
        requests.add(request);
        handler.resolve(
          Response<dynamic>(
            requestOptions: request,
            data: {
              'data': <dynamic>[],
              'current_page': 1,
              'last_page': 1,
              'total': 0,
            },
          ),
        );
      });
  });

  tearDown(() {
    apiClient.dio.close(force: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
  });

  group('ApiClient mine parameter logic', () {
    test('mine=true menghasilkan query params mine=1', () async {
      await apiClient.getLostReports(mine: true);

      expect(requests.single.queryParameters['mine'], 1);
    });

    test('mine=false tidak menambahkan query params mine', () async {
      await apiClient.getLostReports(mine: false);

      expect(requests.single.queryParameters.containsKey('mine'), isFalse);
    });

    test('default mine=false tidak menambahkan query params mine', () async {
      await apiClient.getLostReports();

      expect(requests.single.queryParameters.containsKey('mine'), isFalse);
    });

    test('mine bisa dikombinasi dengan parameter lain', () async {
      await apiClient.getFoundReports(
        mine: true,
        status: 'pending',
        page: 3,
      );

      expect(requests.single.queryParameters['mine'], 1);
      expect(requests.single.queryParameters['status'], 'pending');
      expect(requests.single.queryParameters['page'], 3);
    });
  });
}
