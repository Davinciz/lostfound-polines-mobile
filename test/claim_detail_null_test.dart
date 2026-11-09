import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';

import 'support/fake_http_client_adapter.dart';

void main() {
  testWidgets('ClaimDetailScreen dengan kedua laporan null tidak crash', (
    tester,
  ) async {
    final api = _fakeApi();
    final claim = Claim(id: 'c-1', reason: 'Test', status: ClaimStatus.pending);

    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api,
        child: ChangeNotifierProvider(
          create: (_) => AuthProvider(api),
          child: MaterialApp(home: ClaimDetailScreen(claim: claim)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Barang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ClaimDetailScreen dengan satu sisi null tidak crash', (
    tester,
  ) async {
    final api = _fakeApi();
    final claim = Claim(
      id: 'c-2',
      foundReportId: 'fr-1',
      reason: 'Test',
      status: ClaimStatus.pending,
    );

    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api,
        child: ChangeNotifierProvider(
          create: (_) => AuthProvider(api),
          child: MaterialApp(home: ClaimDetailScreen(claim: claim)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Barang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ApiClient _fakeApi() {
  final api = ApiClient();
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = FakeHttpClientAdapter(
    (request, handler) => handler.resolve(
      Response(
        requestOptions: request,
        data: {'id': 'refreshed', 'status': 'pending', 'reason': ''},
      ),
    ),
  );
  return api;
}
