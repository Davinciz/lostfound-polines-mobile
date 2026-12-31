import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/utils/time_ago.dart';

import 'support/fake_http_client_adapter.dart';

void main() {
  testWidgets('claim date fits 360 px at double text size', (tester) async {
    await initializeDateFormatting('id_ID');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final date = DateTime.utc(2026, 12, 11, 19, 30);
    final api = _fakeApi((request, handler) {
      handler.resolve(
        Response(
          requestOptions: request,
          data: {
            'id': 'c-1',
            'created_at': date.toIso8601String(),
            'status': 'pending',
          },
        ),
      );
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider(create: (_) => AuthProvider(api)),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: ClaimDetailScreen(
            claim: Claim.fromJson({'id': 'c-1', 'status': 'pending'}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final label = find.text('Tanggal pengajuan');
    final value = find.text(formatDate(date, withTime: true));
    await tester.ensureVisible(label);
    expect(value, findsOneWidget);
    expect(tester.getTopRight(label).dx, lessThan(tester.getTopLeft(value).dx));
    expect(tester.getTopRight(value).dx, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });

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
