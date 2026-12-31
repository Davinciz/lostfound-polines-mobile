import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/screens/claim/my_claims_screen.dart';
import 'package:campus_lostfound_mobile/widgets/network_error_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  final List<Object?> outcomes;
  int calls = 0;

  _Api(this.outcomes);

  @override
  Future<PaginatedResponse<Claim>> getClaims({
    String? status,
    int page = 1,
    int perPage = 20,
  }) async {
    final outcome = calls < outcomes.length ? outcomes[calls] : null;
    calls++;
    if (outcome != null) throw outcome;
    return PaginatedResponse(
      data: [
        Claim(
          id: 'claim-1',
          status: ClaimStatus.pending,
          reason: 'Bukti kepemilikan',
        ),
      ],
      currentPage: 1,
      lastPage: 1,
      total: 1,
    );
  }
}

DioException _networkError() => DioException(
  requestOptions: RequestOptions(path: '/claims'),
  type: DioExceptionType.connectionError,
);

DioException _serverError() => DioException(
  requestOptions: RequestOptions(path: '/claims'),
  response: Response(
    requestOptions: RequestOptions(path: '/claims'),
    statusCode: 500,
    data: {'message': 'Internal Server Error'},
  ),
  type: DioExceptionType.badResponse,
);

Widget _app(_Api api) => Provider<ApiClient>.value(
  value: api,
  child: const MaterialApp(home: MyClaimsScreen()),
);

void main() {
  testWidgets('error koneksi menampilkan state offline', (tester) async {
    final api = _Api([_networkError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsOneWidget);
  });

  testWidgets('error server menampilkan pesan server', (tester) async {
    final api = _Api([_serverError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkErrorState), findsNothing);
    expect(find.text('Server bermasalah'), findsOneWidget);
  });

  testWidgets('coba lagi memuat ulang dan menampilkan claim', (tester) async {
    final api = _Api([_networkError()]);
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(api.calls, 2);
    expect(find.text('Barang'), findsOneWidget);
    expect(find.byType(NetworkErrorState), findsNothing);
  });
}
