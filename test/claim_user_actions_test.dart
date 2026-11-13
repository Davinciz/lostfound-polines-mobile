import 'dart:async';
import 'dart:io';

import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/claim.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/claim/claim_detail_screen.dart';
import 'package:campus_lostfound_mobile/screens/claim/my_claims_screen.dart';
import 'package:campus_lostfound_mobile/utils/api_error.dart';
import 'package:campus_lostfound_mobile/widgets/claim_actions.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_http_client_adapter.dart';

Map<String, dynamic> payload(String status, {bool found = true}) => {
  'id': 'claim-one',
  'claimant_id': 'sender',
  'status': status,
  'reason': 'Ciri barang sesuai',
  'closed_reason': ['rejected', 'withdrawn'].contains(status)
      ? 'Ciri berbeda'
      : null,
  'closed_by': status == 'rejected' ? 'receiver' : null,
  'found_report': found
      ? {
          'id': 'uuid-found',
          'code': 'FND-001',
          'reporter_id': 'receiver',
          'title': 'Dompet',
        }
      : null,
  'lost_report': found
      ? null
      : {
          'id': 'uuid-lost',
          'code': 'LST-001',
          'reporter_id': 'receiver',
          'title': 'Kunci',
        },
};

ApiClient mockApi(FakeRequestCallback request) {
  final api = ApiClient();
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = FakeHttpClientAdapter(request);
  return api;
}

Future<void> pumpDetail(
  WidgetTester tester,
  Claim claim,
  String user,
  ApiClient api,
) async {
  final auth = AuthProvider(api)..updateUser(User(id: user, name: user));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(home: ClaimDetailScreen(claim: claim)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final found in [true, false]) {
    for (final user in ['sender', 'receiver']) {
      for (final status in ClaimStatus.values) {
        testWidgets('$user ${status.name} target ${found ? 'found' : 'lost'}', (
          tester,
        ) async {
          final api = mockApi(
            (o, h) => h.reject(DioException(requestOptions: o)),
          );
          await pumpDetail(
            tester,
            Claim.fromJson(payload(status.name, found: found)),
            user,
            api,
          );
          expect(find.text(found ? 'FND-001' : 'LST-001'), findsOneWidget);
          expect(find.text(found ? 'uuid-found' : 'uuid-lost'), findsNothing);
          final claimant = user == 'sender';
          final pending = status == ClaimStatus.pending;
          final accepted = status == ClaimStatus.accepted;
          expect(
            find.text('Batalkan Claim'),
            claimant && (pending || accepted) ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(found ? 'Cocok' : 'Ya, ini barang saya'),
            !claimant && pending ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(found ? 'Tidak cocok' : 'Bukan barang saya'),
            !claimant && pending ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Barang sudah diserahkan'),
            accepted ? findsOneWidget : findsNothing,
          );
          if (pending) {
            expect(
              find.textContaining(
                claimant
                    ? 'Kamu mengajukan claim.'
                    : found
                    ? 'Seseorang mengklaim'
                    : 'Seseorang menemukan',
              ),
              findsOneWidget,
            );
          }
          if (accepted) {
            expect(
              find.textContaining('Koordinasikan waktu dan tempat'),
              findsOneWidget,
            );
          }
          if (status == ClaimStatus.rejected) {
            expect(
              find.text('Claim ditolak. Alasan: Ciri berbeda'),
              findsOneWidget,
            );
          }
          if (status == ClaimStatus.withdrawn) {
            expect(
              find.text('Claim dibatalkan. Alasan: Ciri berbeda'),
              findsOneWidget,
            );
          }
          if (status == ClaimStatus.returned) {
            expect(
              find.text('Barang sudah diserahkan. Terima kasih!'),
              findsOneWidget,
            );
          }
          expect(find.text('Catatan admin'), findsNothing);
        });
      }
    }
  }

  for (final action in ['reject', 'withdraw']) {
    testWidgets(
      '$action requires non-whitespace reason, POST then GET refresh',
      (tester) async {
        final calls = <RequestOptions>[];
        var getCalls = 0;
        final api = mockApi((o, h) {
          calls.add(o);
          final status = o.method == 'GET' && ++getCalls == 1
              ? 'pending'
              : action == 'reject'
              ? 'rejected'
              : 'withdrawn';
          h.resolve(Response(requestOptions: o, data: payload(status)));
        });
        await pumpDetail(
          tester,
          Claim.fromJson(payload('pending')),
          action == 'reject' ? 'receiver' : 'sender',
          api,
        );
        await tester.tap(
          find.text(action == 'reject' ? 'Tidak cocok' : 'Batalkan Claim'),
        );
        await tester.pumpAndSettle();
        final confirm = find.widgetWithText(FilledButton, 'Konfirmasi');
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.enterText(find.byType(TextField), '  Tidak sesuai  ');
        await tester.pump();
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(calls.map((o) => '${o.method} ${o.path}'), [
          'GET /claims/claim-one',
          'POST /claims/claim-one/$action',
          'GET /claims/claim-one',
        ]);
        expect(calls[1].data, {'reason': 'Tidak sesuai'});
        expect(
          find.text(
            action == 'reject'
                ? 'Claim ditolak. Alasan: Ciri berbeda'
                : 'Claim dibatalkan. Alasan: Ciri berbeda',
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('accept warning, duplicate tap blocked, refresh accepted', (
    tester,
  ) async {
    final pending = Completer<void>();
    var posts = 0;
    var getCalls = 0;
    final api = mockApi((o, h) async {
      if (o.method == 'POST') {
        posts++;
        await pending.future;
      }
      final status = o.method == 'GET' && ++getCalls == 1
          ? 'pending'
          : 'accepted';
      h.resolve(Response(requestOptions: o, data: payload(status)));
    });
    await pumpDetail(
      tester,
      Claim.fromJson(payload('pending')),
      'receiver',
      api,
    );
    await tester.tap(find.text('Cocok'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Pastikan ini benar pemilik/barang asli. Laporan akan dikunci dan claim lain dibekukan.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Konfirmasi'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Cocok'))
          .onPressed,
      isNull,
    );
    expect(posts, 1);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Barang sudah diserahkan'), findsOneWidget);
  });

  testWidgets('handover cannot send without one photo', (tester) async {
    final api = mockApi((o, h) => h.reject(DioException(requestOptions: o)));
    await pumpDetail(
      tester,
      Claim.fromJson(payload('accepted')),
      'receiver',
      api,
    );
    await tester.ensureVisible(find.text('Barang sudah diserahkan'));
    await tester.tap(find.text('Barang sudah diserahkan'));
    await tester.pumpAndSettle();
    expect(
      find.text('Upload foto bukti serah terima. Wajib 1 foto.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Kirim'))
          .onPressed,
      isNull,
    );
    expect(find.byType(ClaimTransferDialog), findsOneWidget);
  });

  testWidgets('admin note shown only for admin rejection contract', (
    tester,
  ) async {
    final api = mockApi((o, h) => h.reject(DioException(requestOptions: o)));
    final data = payload('rejected')..['admin_note'] = 'Review admin';
    await pumpDetail(tester, Claim.fromJson(data), 'sender', api);
    expect(find.text('Catatan admin'), findsNothing);
    data['closed_reason'] = null;
    data['closed_by'] = null;
    await tester.pumpWidget(const SizedBox());
    await pumpDetail(tester, Claim.fromJson(data), 'sender', api);
    expect(find.text('Catatan admin'), findsOneWidget);
  });

  testWidgets(
    'receiver appears in Claim Saya and list reloads after returning',
    (tester) async {
      var loads = 0;
      final api = mockApi((o, h) {
        if (o.method == 'GET' && o.path == '/claims') {
          loads++;
          h.resolve(
            Response(
              requestOptions: o,
              data: {
                'data': [payload(loads == 1 ? 'pending' : 'accepted')],
                'current_page': 1,
                'last_page': 1,
                'total': 1,
              },
            ),
          );
        } else {
          h.resolve(Response(requestOptions: o, data: payload('pending')));
        }
      });
      final auth = AuthProvider(api)..updateUser(User(id: 'receiver'));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: api),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: const MaterialApp(home: MyClaimsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dompet'));
      await tester.pumpAndSettle();
      expect(find.text('Cocok'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(loads, 2);
    },
  );

  test(
    'safe legacy parsing, optional own report and conversation claim id',
    () {
      final legacy = Claim.fromJson({
        'status': 'pending',
        'accepted_at': 'invalid',
        'closed_by': 4,
      });
      expect(legacy.acceptedAt, isNull);
      expect(legacy.closedReason, isNull);
      expect(legacy.closedBy, isNull);
      expect(legacy.isReceiver(''), isFalse);
      final data = payload('pending')
        ..['lost_report'] = {'reporter_id': 'sender'};
      expect(Claim.fromJson(data).receiverId, 'receiver');
      expect(Claim.fromJson(data).targetsFound, isTrue);
      expect(
        Conversation.fromJson({'claim_id': 'claim-one'}).claimId,
        'claim-one',
      );
      expect(Conversation.fromJson({}).claimId, isNull);
    },
  );

  test('four endpoint contracts include multipart POST with PATCH override and direct Claim response', () async {
    final calls = <RequestOptions>[];
    final api = mockApi((o, h) {
      calls.add(o);
      h.resolve(Response(requestOptions: o, data: payload('returned')));
    });
    final directory = await Directory.systemTemp.createTemp('claim-test-');
    try {
      final file = await File('${directory.path}/proof.jpg')
          .writeAsBytes([1, 2, 3]);
      await api.acceptClaim('one');
      await api.rejectClaim('one', 'Tidak cocok');
      await api.withdrawClaim('one', 'Batal');
      final result = await api.markTransferred('one', file);
      expect(result.status, ClaimStatus.returned);
      expect(calls.map((o) => '${o.method} ${o.path}'), [
        'POST /claims/one/accept',
        'POST /claims/one/reject',
        'POST /claims/one/withdraw',
        'POST /claims/one/mark-transferred',
      ]);
      expect(calls[1].data, {'reason': 'Tidak cocok'});
      expect(calls[2].data, {'reason': 'Batal'});
      expect(calls.last.contentType, startsWith('multipart/form-data'));
      expect(Map.fromEntries((calls.last.data as FormData).fields), {
        '_method': 'PATCH',
      });
      expect((calls.last.data as FormData).files.single.key, 'proof_photo');
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('403 and 422 translated to Indonesian', () {
    String message(int status, dynamic data) {
      final request = RequestOptions(path: '/claims/one');
      return apiErrorMessage(
        DioException(
          requestOptions: request,
          response: Response(
            requestOptions: request,
            statusCode: status,
            data: data,
          ),
        ),
      );
    }

    expect(
      message(403, {'message': 'This action is unauthorized.'}),
      contains('tidak memiliki izin'),
    );
    expect(
      message(422, {
        'errors': {
          'reason': ['The reason field is required.'],
        },
      }),
      'Alasan wajib diisi.',
    );
    expect(
      message(422, {'message': 'Claim is not pending and cannot be accepted'}),
      contains('tidak dapat disetujui'),
    );
    expect(
      message(422, {
        'errors': {
          'proof_photo': ['The proof photo must be an image.'],
        },
      }),
      'Foto bukti harus berupa gambar JPG, JPEG, PNG, atau WebP.',
    );
    for (final validation in {
      'The proof photo field is required.': 'Foto bukti belum diterima server. Pilih foto lalu coba kirim kembali.',
      'The proof photo must be a file of type: jpg, jpeg, png, webp.':
          'Foto bukti harus berupa gambar JPG, JPEG, PNG, atau WebP.',
      'The proof photo field must not be greater than 5120 kilobytes.':
          'Ukuran foto bukti maksimal 5 MB.',
      'The proof photo failed to upload.':
          'Foto bukti gagal diunggah. Coba kirim kembali.',
    }.entries) {
      expect(
        message(422, {
          'errors': {
            'proof_photo': [validation.key],
          },
        }),
        validation.value,
      );
    }
  });
}
