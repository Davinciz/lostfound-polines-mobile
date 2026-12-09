import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/screens/home/search_screen.dart';
import 'package:campus_lostfound_mobile/widgets/network_error_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  final List<Object?> outcomes;
  final lostCalls = <(String?, String?, int)>[];
  final foundCalls = <(String?, String?, int)>[];

  _Api(this.outcomes);

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    final index = lostCalls.length;
    final outcome = index < outcomes.length ? outcomes[index] : null;
    lostCalls.add((search, status, page));
    if (outcome != null) throw outcome;
    return PaginatedResponse(
      data: [_lost],
      currentPage: 1,
      lastPage: 1,
      total: 1,
    );
  }

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    foundCalls.add((search, status, page));
    return PaginatedResponse(data: [], currentPage: 1, lastPage: 1, total: 0);
  }

  static final _lost = LostReport.fromJson({
    'id': 'lost-1',
    'reporter_id': 'user-1',
    'title': 'Dompet tertinggal',
    'description': 'Di kantin',
    'category': 'dompet',
    'lost_date': '2024-01-02T03:04:05Z',
    'photo_urls': <String>[],
    'status': 'pending',
    'created_at': '2024-01-02T03:04:05Z',
    'updated_at': '2024-01-02T03:04:05Z',
  });
}

DioException _networkError() => DioException(
  requestOptions: RequestOptions(path: '/reports'),
  type: DioExceptionType.connectionError,
);

DioException _serverError() => DioException(
  requestOptions: RequestOptions(path: '/reports'),
  response: Response(
    requestOptions: RequestOptions(path: '/reports'),
    statusCode: 500,
    data: {'message': 'Internal Server Error'},
  ),
  type: DioExceptionType.badResponse,
);

Widget _app(_Api api) => Provider<ApiClient>.value(
  value: api,
  child: const MaterialApp(home: SearchScreen()),
);

Future<void> _openSearch(WidgetTester tester, _Api api) async {
  addTearDown(api.dio.close);
  await tester.pumpWidget(_app(api));
  await tester.pumpAndSettle();
  expect(api.lostCalls, [(null, 'pending', 1)]);
  expect(api.foundCalls, [(null, 'pending', 1)]);
  expect(tester.testTextInput.isVisible, isFalse);
}

void main() {
  testWidgets('error koneksi pada pemuatan awal menampilkan state offline', (
    tester,
  ) async {
    final api = _Api([_networkError()]);
    await _openSearch(tester, api);

    expect(find.byType(NetworkErrorState), findsOneWidget);
    expect(find.text('Coba Lagi').hitTestable(), findsOneWidget);
    expect(find.text('Dompet tertinggal'), findsNothing);
  });

  testWidgets('error server pada pemuatan awal menampilkan pesan server', (
    tester,
  ) async {
    final api = _Api([_serverError()]);
    await _openSearch(tester, api);

    expect(find.byType(NetworkErrorState), findsNothing);
    expect(find.text('Server bermasalah'), findsOneWidget);
    expect(find.text('Internal Server Error'), findsOneWidget);
    expect(find.text('Coba Lagi').hitTestable(), findsOneWidget);
  });

  testWidgets('coba lagi mengulang pemuatan awal setelah koneksi pulih', (
    tester,
  ) async {
    final api = _Api([_networkError()]);
    await _openSearch(tester, api);
    final offline = find.byType(NetworkErrorState);
    expect(offline, findsOneWidget);
    final retry = find.descendant(
      of: offline,
      matching: find.text('Coba Lagi'),
    );

    await tester.tap(retry);
    await tester.pumpAndSettle();

    final expected = [(null, 'pending', 1), (null, 'pending', 1)];
    expect(api.lostCalls, expected);
    expect(api.foundCalls, expected);
    expect(find.text('Dompet tertinggal').hitTestable(), findsOneWidget);
    expect(offline, findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
