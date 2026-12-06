import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/home/home_screen.dart';
import 'package:campus_lostfound_mobile/screens/profil/profil_screen.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/widgets/home_profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  @override
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async =>
      PaginatedResponse(data: [], currentPage: 1, lastPage: 1, total: 0);

  @override
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async =>
      PaginatedResponse(data: [], currentPage: 1, lastPage: 1, total: 0);
}

Widget _app({
  required ApiClient api,
  required AuthProvider auth,
  VoidCallback? onOpenProfile,
}) => MultiProvider(
  providers: [
    Provider<ApiClient>.value(value: api),
    ChangeNotifierProvider<AuthProvider>.value(value: auth),
    Provider<ChatService>(create: (_) => ChatService(api)),
  ],
  child: MaterialApp(home: HomeScreen(onOpenProfile: onOpenProfile)),
);

void main() {
  testWidgets('avatar foto dan fallback inisial tampil tanpa ikon lonceng', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(
          id: 'me',
          name: 'Mahasiswa Polines',
          profileImageUrl: 'https://example.test/avatar.jpg',
        ),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    expect(find.byType(HomeProfileAvatar), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon && widget.icon.toString().contains('notifications'),
      ),
      findsNothing,
    );

    final image = tester.widget<Image>(
      find
          .descendant(
            of: find.byType(HomeProfileAvatar),
            matching: find.byType(Image),
          )
          .first,
    );
    expect(image.image, isA<NetworkImage>());

    auth.updateUser(User(id: 'me', name: 'Mahasiswa Polines'));
    await tester.pump();

    expect(find.text('MP'), findsOneWidget);
  });

  testWidgets('tap avatar memanggil onOpenProfile ketika diberikan', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(User(id: 'me', name: 'Mahasiswa Polines'));
    var opened = 0;

    await tester.pumpWidget(
      _app(api: api, auth: auth, onOpenProfile: () => opened++),
    );
    await tester.pump();

    await tester.tap(find.byType(HomeProfileAvatar));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('tap avatar mendorong route ProfilScreen sebagai fallback', (
    tester,
  ) async {
    final api = _Api();
    final auth = AuthProvider(api)
      ..updateUser(
        User(id: 'me', name: 'Mahasiswa Polines', email: 'test@example.test'),
      );

    await tester.pumpWidget(_app(api: api, auth: auth));
    await tester.pump();

    await tester.tap(find.byType(HomeProfileAvatar));
    await tester.pumpAndSettle();

    expect(find.byType(ProfilScreen), findsOneWidget);
  });
}
