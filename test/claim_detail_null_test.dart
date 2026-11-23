import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';

import 'support/fake_http_client_adapter.dart';

void main() {
  testWidgets('ClaimDetailScreen dengan kedua laporan null tidak crash', (
    tester,
  ) async {
    final refresh = Completer<void>();
    RequestOptions? pendingRequest;
    final api = _fakeApi((request, handler) async {
      pendingRequest = request;
      await refresh.future;
      handler.resolve(
        Response(
          requestOptions: request,
          data: {
            'id': 'c-1',
            'status': 'pending',
            'reason': 'Dari server',
            'lost_report': null,
            'found_report': null,
          },
        ),
      );
    });
    final claim = Claim(
      id: 'c-1',
      reason: 'Data awal',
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
    expect(find.text('Barang'), findsOneWidget);
    expect(find.text('Data awal'), findsOneWidget);
    refresh.complete();
    await tester.pumpAndSettle();
    expect(pendingRequest!.path, '/claims/c-1');
    expect(find.text('Dari server'), findsOneWidget);
    expect(find.text('Barang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ClaimDetailScreen dengan satu sisi null tidak crash', (
    tester,
  ) async {
    final refresh = Completer<void>();
    RequestOptions? pendingRequest;
    final api = _fakeApi((request, handler) async {
      pendingRequest = request;
      await refresh.future;
      handler.resolve(
        Response(
          requestOptions: request,
          data: {
            'id': 'c-2',
            'status': 'pending',
            'reason': 'Dari server',
            'lost_report': null,
            'found_report': {
              'id': 'fr-1',
              'reporter_id': 'receiver',
              'title': 'Barang hasil refresh',
              'code': 'FND-2',
              'description': '',
              'category': 'lainnya',
              'found_date': '2026-11-12T00:00:00Z',
              'latitude': 0,
              'longitude': 0,
              'photo_urls': [],
              'status': 'pending',
              'created_at': '2026-11-12T00:00:00Z',
              'updated_at': '2026-11-12T00:00:00Z',
            },
          },
        ),
      );
    });
    final claim = Claim(
      id: 'c-2',
      foundReportId: 'fr-1',
      foundReport: FoundReport(
        id: 'fr-1',
        reporterId: 'receiver',
        title: 'Barang awal',
        description: '',
        category: 'lainnya',
        foundDate: DateTime(2026, 11, 12),
        latitude: 0,
        longitude: 0,
        photoUrls: const [],
        status: FoundStatus.pending,
        createdAt: DateTime(2026, 11, 12),
        updatedAt: DateTime(2026, 11, 12),
      ),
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
    expect(find.text('Barang awal'), findsOneWidget);
    expect(find.text('FND-2'), findsNothing);
    refresh.complete();
    await tester.pumpAndSettle();
    expect(pendingRequest!.path, '/claims/c-2');
    expect(find.text('Barang hasil refresh'), findsOneWidget);
    expect(find.text('FND-2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ApiClient _fakeApi(FakeRequestCallback onRequest) {
  final api = ApiClient();
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = FakeHttpClientAdapter(onRequest);
  return api;
}
