import 'package:campus_lostfound_mobile/widgets/network_error_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('menampilkan judul dan tombol coba lagi', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: NetworkErrorState(onRetry: _noop)),
      ),
    );

    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('tap coba lagi memanggil callback', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NetworkErrorState(onRetry: () => retried = true)),
      ),
    );

    await tester.tap(find.text('Coba Lagi'));

    expect(retried, isTrue);
  });

  testWidgets('mode compact tidak menampilkan layout penuh', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: NetworkErrorState(onRetry: _noop, compact: true)),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.wifi_off &&
            widget.size == 36,
      ),
      findsNothing,
    );
    expect(find.byType(Row), findsOneWidget);
    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}

void _noop() {}
