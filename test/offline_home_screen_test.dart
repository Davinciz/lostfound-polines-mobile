import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/widgets/network_error_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  final List<Object?> lostOutcomes;
  final List<Object?> foundOutcomes;
  int lostCalls = 0;
  int foundCalls = 0;

  _Api({this.lostOutcomes = const [], this.foundOutcomes = const []});

  Object? _outcome(List<Object?> outcomes, int call) =>
      call < outcomes.length ? outcomes[call] : null;

  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    final outcome = _outcome(lostOutcomes, lostCalls++);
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
    final outcome = _outcome(foundOutcomes, foundCalls++);
    if (outcome != null) throw outcome;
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

Widget _app(_Api api) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    ChangeNotifierProvider(create: (_) => AuthProvider(api)),
  ],
  child: const MaterialApp(home: HomeScreen()),
);

void main() {
  testWidgets('error koneksi menampilkan state offline', (tester) async {
    final api = _Api(lostOutcomes: [_networkError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsOneWidget);
  });

  testWidgets('error server menampilkan pesan server', (tester) async {
    final api = _Api(lostOutcomes: [_serverError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsNothing);
    expect(find.textContaining('Server bermasalah'), findsOneWidget);
  });

  testWidgets('coba lagi memuat data dan mempertahankan data bersama banner', (
    tester,
  ) async {
    final api = _Api(foundOutcomes: [_networkError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.text('Dompet tertinggal'), findsOneWidget);
    expect(
      tester.widget<NetworkErrorState>(find.byType(NetworkErrorState)).compact,
      isTrue,
    );

    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(api.lostCalls, 2);
    expect(api.foundCalls, 2);
    expect(find.text('Dompet tertinggal'), findsOneWidget);
    expect(find.byType(NetworkErrorState), findsNothing);
  });
}
