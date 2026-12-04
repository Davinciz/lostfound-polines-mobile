import 'package:campus_lostfound_mobile/api/api_client.dart';
import 'package:campus_lostfound_mobile/models/conversation.dart';
import 'package:campus_lostfound_mobile/models/found_report.dart';
import 'package:campus_lostfound_mobile/models/lost_report.dart';
import 'package:campus_lostfound_mobile/models/user.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_provider.dart';
import 'package:campus_lostfound_mobile/screens/auth/auth_wrapper.dart';
import 'package:campus_lostfound_mobile/services/chat_service.dart';
import 'package:campus_lostfound_mobile/services/fcm_service.dart';
import 'package:campus_lostfound_mobile/services/notification_router.dart';
import 'package:campus_lostfound_mobile/services/unread_badge_notifier.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Api extends ApiClient {
  final List<Object?> meOutcomes;
  final User? cachedUser;
  int meCalls = 0;
  bool tokenExists = true;
  bool logoutCalled = false;

  _Api({
    this.meOutcomes = const [],
    User? cachedUser,
    bool hasCachedUser = true,
  }) : cachedUser = hasCachedUser
           ? cachedUser ?? User(id: 'cached-user')
           : null;

  @override
  Future<bool> isAuthenticated() async => tokenExists;

  @override
  Future<User?> getCachedUser() async => cachedUser;

  @override
  Future<User> me() async {
    final outcome = meCalls < meOutcomes.length ? meOutcomes[meCalls] : null;
    meCalls++;
    if (outcome != null) throw outcome;
    return User(id: 'server-user');
  }

  @override
  Future<void> saveCachedUser(User user) async {}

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

  @override
  Future<List<Conversation>> getConversations({bool archived = false}) async =>
      [];

  @override
  Future<void> logout() async {
    logoutCalled = true;
    tokenExists = false;
  }
}

DioException _networkError() => DioException(
  requestOptions: RequestOptions(path: '/users/me'),
  type: DioExceptionType.connectionError,
);

DioException _unauthorized() => DioException(
  requestOptions: RequestOptions(path: '/users/me'),
  response: Response(
    requestOptions: RequestOptions(path: '/users/me'),
    statusCode: 401,
  ),
  type: DioExceptionType.badResponse,
);

void main() {
  test('offline startup retains cached login and token', () async {
    final api = _Api(meOutcomes: [_networkError()]);
    final auth = AuthProvider(api);

    await auth.checkAuth();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.user?.id, 'cached-user');
    expect(auth.hasNetworkError, isTrue);
    expect(auth.isLoading, isFalse);
    expect(api.logoutCalled, isFalse);
    expect(api.tokenExists, isTrue);
  });

  test('online startup keeps normal authenticated session', () async {
    final api = _Api();
    final auth = AuthProvider(api);

    await auth.checkAuth();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.user?.id, 'cached-user');
    expect(auth.hasNetworkError, isFalse);
    expect(auth.isLoading, isFalse);
    expect(api.meCalls, 1);
    expect(api.logoutCalled, isFalse);
  });

  test('401 from session validation logs out and removes token', () async {
    final api = _Api(meOutcomes: [_unauthorized()]);
    final auth = AuthProvider(api);

    await auth.checkAuth();
    await Future<void>.delayed(Duration.zero);

    expect(auth.isAuthenticated, isFalse);
    expect(api.logoutCalled, isTrue);
    expect(api.tokenExists, isFalse);
  });

  testWidgets('offline auth wrapper offers retry', (tester) async {
    final api = _Api(meOutcomes: [_networkError()]);
    final auth = AuthProvider(api);
    final unread = UnreadBadgeNotifier(
      loadConversations: () => api.getConversations(),
      isSessionActive: () => auth.isAuthenticated,
    )..startSession();
    addTearDown(unread.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UnreadBadgeNotifier>.value(value: unread),
          Provider<ChatService>(
            create: (_) => ChatService(api),
            dispose: (_, service) => service.dispose(),
          ),
          Provider<FcmService>(
            create: (_) => FcmService(
              apiClient: api,
              auth: auth,
              router: NotificationRouter(
                navigatorKey: GlobalKey<NavigatorState>(),
                apiClient: api,
                auth: auth,
              ),
              unreadBadgeNotifier: unread,
              enabled: false,
            ),
            dispose: (_, service) => service.dispose(),
          ),
        ],
        child: const MaterialApp(home: AuthWrapper()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(auth.isAuthenticated, isTrue);
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(api.meCalls, 2);
    expect(auth.isAuthenticated, isTrue);
    expect(find.text('Coba Lagi'), findsNothing);
  });
}
