import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../models/auth_response.dart';
import '../models/lost_report.dart';
import '../models/found_report.dart';
import '../models/claim.dart';
import '../models/user.dart';
import '../models/conversation.dart';
import '../models/chat_message.dart';
import '../utils/json_utils.dart';

/// In-memory authorization snapshot; never included in diagnostics.
class FcmAuth {
  FcmAuth(this._token);

  final String _token;
}

const _fixedAuth = 'fixedAuth';
const _skipSessionExpiry = 'skipSessionExpiry';
const _sensitiveRequest = 'sensitiveRequest';

// Secure storage is shared by all clients. Keep token comparison and deletion
// in the same queue as login writes so a late 401 cannot erase a new session.
Future<void>? _authStorageWrite;

Future<void> _mutateAuthStorage(Future<void> Function() mutation) {
  final previous = _authStorageWrite ?? Future<void>.value();
  final operation = previous.then((_) => mutation());
  final settled = operation.then<void>((_) {}, onError: (_, _) {});
  _authStorageWrite = settled;
  settled.then((_) {
    if (identical(settled, _authStorageWrite)) _authStorageWrite = null;
  });
  return operation;
}

typedef ChatImageAccess = ({String url, Map<String, String> headers});

class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://campus.example.invalid/api',
  );

  final Dio _dio;
  final FlutterSecureStorage _storage;
  final VoidCallback? onSessionExpired;
  CancelToken _chatPhotoRequests = CancelToken();

  // Expose dio for services that need it (e.g., UploadService)
  Dio get dio => _dio;

  ApiClient({this.onSessionExpired})
    : _storage = const FlutterSecureStorage(),
      _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      ) {
    _dio.interceptors.add(
      AuthInterceptor(_storage, onSessionExpired, discardChatPhotos),
    );
    if (kDebugMode) {
      // ponytail: log network only in debug; never print request headers.
      _dio.interceptors.add(
        _AppLogInterceptor(
          request: true,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
        ),
      );
    }
  }

  // Auth
  Future<AuthResponse> googleLogin(
    String idToken, {
    ValueChanged<User>? beforeSavingSession,
  }) async {
    final response = await _dio.post(
      '/auth/google',
      data: {'id_token': idToken},
    );
    final data = AuthResponse.fromJson(response.data);
    await _mutateAuthStorage(() async {
      beforeSavingSession?.call(data.user);
      if (await _storage.read(key: 'auth_token') != null) {
        await discardChatPhotos();
      }
      await _storage.write(key: 'auth_token', value: data.token);
      await _storage.write(key: 'user', value: jsonEncode(data.user.toJson()));
      AuthInterceptor.resetLogoutFlag();
    });
    return data;
  }

  Future<User> me() async {
    final response = await _dio.get('/users/me');
    return User.fromJson(response.data);
  }

  Future<FcmAuth?> captureFcmAuth() async {
    final token = await _storage.read(key: 'auth_token');
    return token == null || token.isEmpty ? null : FcmAuth(token);
  }

  Options _fcmOptions(FcmAuth? auth, {bool cleanup = false}) => Options(
    headers: auth == null ? null : {'Authorization': 'Bearer ${auth._token}'},
    extra: {
      _fixedAuth: auth != null,
      _skipSessionExpiry: cleanup,
      _sensitiveRequest: true,
    },
  );

  Future<void> updateFcmToken(
    String fcmToken, {
    FcmAuth? auth,
    CancelToken? cancelToken,
  }) async {
    await _dio.put(
      '/users/me/fcm-token',
      data: {'fcm_token': fcmToken},
      options: _fcmOptions(auth),
      cancelToken: cancelToken,
    );
  }

  Future<void> releaseFcmToken(
    String fcmToken, {
    required FcmAuth auth,
    required CancelToken cancelToken,
  }) async {
    await _dio.delete<void>(
      '/users/me/fcm-token',
      data: {'fcm_token': fcmToken},
      options: _fcmOptions(auth, cleanup: true),
      cancelToken: cancelToken,
    );
  }

  Future<void> updateWaVisibility(bool visible) async {
    await _dio.put('/users/me/wa-visibility', data: {'wa_visible': visible});
  }

  Future<User> updateWhatsApp(String? phoneNumber) async {
    final response = await _dio.put(
      '/users/me/whatsapp',
      data: {'whatsapp': phoneNumber},
    );
    return User.fromJson(response.data);
  }

  // Lost Reports
  Future<PaginatedResponse<LostReport>> getLostReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    final params = <String, dynamic>{'page': page, 'per_page': perPage};
    if (category != null) params['category'] = category;
    if (status != null) params['status'] = status;
    if (search != null) params['search'] = search;
    if (mine) params['mine'] = 1;

    final response = await _dio.get('/lost-reports', queryParameters: params);
    return PaginatedResponse<LostReport>(
      data: (response.data['data'] as List)
          .map((e) => LostReport.fromJson(e))
          .toList(),
      currentPage: parseInt(response.data['current_page']) ?? 1,
      lastPage: parseInt(response.data['last_page']) ?? 1,
      total: parseInt(response.data['total']) ?? 0,
    );
  }

  Future<LostReport> getLostReport(String id) async {
    final response = await _dio.get('/lost-reports/$id');
    return LostReport.fromJson(response.data);
  }

  Future<LostReport> createLostReport(LostReport data) async {
    final response = await _dio.post('/lost-reports', data: data.toJson());
    return LostReport.fromJson(response.data);
  }

  // Found Reports
  Future<PaginatedResponse<FoundReport>> getFoundReports({
    String? category,
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
    bool mine = false,
  }) async {
    final params = <String, dynamic>{'page': page, 'per_page': perPage};
    if (category != null) params['category'] = category;
    if (status != null) params['status'] = status;
    if (search != null) params['search'] = search;
    if (mine) params['mine'] = 1;

    final response = await _dio.get('/found-reports', queryParameters: params);
    return PaginatedResponse<FoundReport>(
      data: (response.data['data'] as List)
          .map((e) => FoundReport.fromJson(e))
          .toList(),
      currentPage: parseInt(response.data['current_page']) ?? 1,
      lastPage: parseInt(response.data['last_page']) ?? 1,
      total: parseInt(response.data['total']) ?? 0,
    );
  }

  Future<FoundReport> getFoundReport(String id) async {
    final response = await _dio.get('/found-reports/$id');
    return FoundReport.fromJson(response.data);
  }

  Future<FoundReport> createFoundReport(FoundReport data) async {
    final response = await _dio.post('/found-reports', data: data.toJson());
    return FoundReport.fromJson(response.data);
  }

  // Claims
  Future<PaginatedResponse<Claim>> getClaims({
    String? status,
    int page = 1,
    int perPage = 20,
  }) async {
    final params = <String, dynamic>{'page': page, 'per_page': perPage};
    if (status != null) params['status'] = status;

    final response = await _dio.get('/claims', queryParameters: params);
    return PaginatedResponse<Claim>(
      data: (response.data['data'] as List)
          .map((e) => Claim.fromJson(e))
          .toList(),
      currentPage: parseInt(response.data['current_page']) ?? 1,
      lastPage: parseInt(response.data['last_page']) ?? 1,
      total: parseInt(response.data['total']) ?? 0,
    );
  }

  Future<Claim> getClaim(String id) async {
    final response = await _dio.get('/claims/$id');
    return Claim.fromJson(response.data);
  }

  Future<Claim> createClaim(Claim data) async {
    final response = await _dio.post('/claims', data: data.toJson());
    return Claim.fromJson(response.data);
  }

  Future<Claim> acceptClaim(String id) async {
    final response = await _dio.post('/claims/$id/accept');
    return Claim.fromJson(response.data);
  }

  Future<Claim> rejectClaim(String id, String reason) async {
    final response = await _dio.post(
      '/claims/$id/reject',
      data: {'reason': reason},
    );
    return Claim.fromJson(response.data);
  }

  Future<Claim> withdrawClaim(String id, String reason) async {
    final response = await _dio.post(
      '/claims/$id/withdraw',
      data: {'reason': reason},
    );
    return Claim.fromJson(response.data);
  }

  Future<Claim> markTransferred(String id, File proofPhoto) async {
    final response = await _dio.post(
      '/claims/$id/mark-transferred',
      data: FormData.fromMap({
        '_method': 'PATCH',
        'proof_photo': await MultipartFile.fromFile(proofPhoto.path),
      }),
      options: Options(contentType: 'multipart/form-data'),
    );
    return Claim.fromJson(response.data);
  }

  // Search
  Future<SearchResponse> search(String query) async {
    final response = await _dio.get('/search', queryParameters: {'q': query});
    return SearchResponse.fromJson(response.data);
  }

  // Chat / Conversations
  Future<Conversation> createConversation({
    String? claimId,
    String? otherUserId,
    String? lostReportId,
    String? foundReportId,
    String? currentUserId,
  }) async {
    final data = <String, dynamic>{};
    if (claimId != null) data['claim_id'] = claimId;
    if (otherUserId != null) data['other_user_id'] = otherUserId;
    if (lostReportId != null) data['lost_report_id'] = lostReportId;
    if (foundReportId != null) data['found_report_id'] = foundReportId;

    final response = await _dio.post('/conversations', data: data);
    return Conversation.fromJson(response.data, currentUserId: currentUserId);
  }

  /// [archived] false → daftar normal; true → daftar arsip (`?archived=1`).
  Future<List<Conversation>> getConversations({bool archived = false}) async {
    final response = await _dio.get(
      '/conversations',
      queryParameters: archived ? {'archived': 1} : null,
    );
    return (response.data as List)
        .map((e) => Conversation.fromJson(e))
        .toList();
  }

  Future<void> archiveConversation(String id) async {
    await _dio.patch('/conversations/$id/archive');
  }

  Future<void> unarchiveConversation(String id) async {
    await _dio.patch('/conversations/$id/unarchive');
  }

  /// "Hapus untuk saya". Server membalas 409 bila claim terkait masih
  /// pending/accepted — biarkan DioException naik ke pemanggil.
  Future<void> deleteConversation(String id) async {
    await _dio.delete('/conversations/$id');
  }

  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    String? beforeId,
  }) async {
    final params = <String, dynamic>{'limit': limit};
    if (beforeId != null) params['before_id'] = beforeId;

    final response = await _dio.get(
      '/conversations/$conversationId/messages',
      queryParameters: params,
    );
    return (response.data as List).map((e) => ChatMessage.fromJson(e)).toList();
  }

  Future<ChatMessage> sendMessage(
    String conversationId,
    String message, {
    File? image,
  }) async {
    final response = await _dio.post(
      '/conversations/$conversationId/messages',
      data: image == null
          ? {'message': message}
          : FormData.fromMap({
              'image': await MultipartFile.fromFile(
                image.path,
                filename: 'chat-photo.jpg',
                contentType: DioMediaType('image', 'jpeg'),
              ),
              if (message.trim().isNotEmpty) 'message': message,
            }),
      options: image == null
          ? null
          : Options(
              contentType: Headers.multipartFormDataContentType,
              extra: {_sensitiveRequest: true},
            ),
    );
    return ChatMessage.fromJson(response.data);
  }

  Future<ChatImageAccess?> chatImageAccess(String messageId, String url) async {
    final base = Uri.parse(_dio.options.baseUrl);
    final image = Uri.tryParse(url);
    if (image == null ||
        !image.hasAuthority ||
        image.scheme != base.scheme ||
        image.host != base.host ||
        image.port != base.port ||
        image.userInfo.isNotEmpty ||
        image.hasQuery ||
        image.hasFragment) {
      return null;
    }
    final endpoint = base.replace(
      pathSegments: [
        ...base.pathSegments.where((segment) => segment.isNotEmpty),
        'messages',
        messageId,
        'image',
      ],
    );
    if (image.path != endpoint.path) return null;

    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) return null;
    return (
      url: endpoint.toString(),
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  Future<Uint8List?> getChatPhoto(String messageId, String imageUrl) async {
    final session = _chatPhotoRequests;
    await _authStorageWrite;
    if (session.isCancelled) return null;
    final access = await chatImageAccess(messageId, imageUrl);
    if (access == null || session.isCancelled) return null;

    final response = await _dio.get<Uint8List>(
      access.url,
      cancelToken: session,
      options: Options(
        headers: access.headers,
        responseType: ResponseType.bytes,
        followRedirects: false,
        extra: {_fixedAuth: true, _sensitiveRequest: true},
      ),
    );
    if (session.isCancelled) return null;
    return response.data;
  }

  Future<void> discardChatPhotos() async {
    _chatPhotoRequests.cancel();
    _chatPhotoRequests = CancelToken();
    try {
      final cache = PaintingBinding.instance.imageCache;
      cache.clear();
      cache.clearLiveImages();
    } catch (_) {
      // A headless caller may have no painting binding.
    }

    try {
      final temporary = await getTemporaryDirectory();
      // Avoid creating the default cache for installations that never used it.
      final cacheDirectory = Directory(
        '${temporary.path}${Platform.pathSeparator}libCachedImageData',
      );
      if (!cacheDirectory.existsSync()) return;
      await CachedNetworkImageProvider.defaultCacheManager.emptyCache();
    } catch (_) {
      // Disk cleanup is best effort if the cache is unavailable.
    }
  }

  Future<void> markConversationRead(String conversationId) async {
    await _dio.patch('/conversations/$conversationId/read');
  }

  // Logout
  Future<void> logout() async {
    await _mutateAuthStorage(() async {
      try {
        await _storage.delete(key: 'auth_token');
        await _storage.delete(key: 'user');
      } finally {
        await discardChatPhotos();
      }
    });
  }

  // Check auth
  Future<bool> isAuthenticated() async {
    final token = await _storage.read(key: 'auth_token');
    return token != null && token.isNotEmpty;
  }

  Future<User?> getCachedUser() async {
    final userJson = await _storage.read(key: 'user');
    if (userJson == null) return null;
    return User.fromJson(jsonDecode(userJson));
  }

  Future<void> saveCachedUser(User user) async {
    await _storage.write(key: 'user', value: jsonEncode(user.toJson()));
  }
}

class AuthInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;
  final VoidCallback? _onSessionExpired;
  final AsyncCallback? _discardChatPhotos;

  /// Guard flag — mencegah logout ganda dari request paralel yang sama-sama 401.
  static bool _isHandling401 = false;

  AuthInterceptor(
    this._storage,
    this._onSessionExpired, [
    this._discardChatPhotos,
  ]);

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[_fixedAuth] == true) {
      handler.next(options);
      return;
    }
    final token = await _storage.read(key: 'auth_token');
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final statusCode = err.response?.statusCode;
    final path = err.requestOptions.path;
    final expireSession = _onSessionExpired;

    // 401 di endpoint selain /auth/google → expired session
    if (expireSession != null &&
        statusCode == 401 &&
        !path.contains('/auth/google') &&
        err.requestOptions.extra[_skipSessionExpiry] != true) {
      try {
        await _mutateAuthStorage(() async {
          final currentToken = await _storage.read(key: 'auth_token');
          if (_isHandling401 ||
              currentToken == null ||
              err.requestOptions.headers['Authorization'] !=
                  'Bearer $currentToken') {
            return;
          }
          _isHandling401 = true;
          try {
            await _storage.delete(key: 'auth_token');
            await _storage.delete(key: 'user');
          } finally {
            final cleanup = _discardChatPhotos?.call();
            try {
              expireSession();
            } finally {
              await cleanup;
            }
          }
        });
      } catch (_) {
        // Let callers receive the original response if local cleanup fails.
      }
    }
    handler.next(err);
  }

  /// Reset flag setelah user berhasil login kembali.
  static void resetLogoutFlag() => _isHandling401 = false;
}

/// Keep FCM and photo uploads out of debug diagnostics.
class _AppLogInterceptor extends LogInterceptor {
  _AppLogInterceptor({
    super.request,
    super.requestHeader,
    super.requestBody,
    super.responseHeader,
    super.responseBody,
    super.error,
  });

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[_sensitiveRequest] == true) {
      handler.next(options);
    } else {
      super.onRequest(options, handler);
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.extra[_sensitiveRequest] == true) {
      handler.next(response);
    } else {
      super.onResponse(response, handler);
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.requestOptions.extra[_sensitiveRequest] == true) {
      handler.next(err);
    } else {
      super.onError(err, handler);
    }
  }
}

class PaginatedResponse<T> {
  final List<T> data;
  final int currentPage;
  final int lastPage;
  final int total;

  PaginatedResponse({
    required this.data,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
}

class SearchResponse {
  final List<LostReport> lostReports;
  final List<FoundReport> foundReports;

  SearchResponse({required this.lostReports, required this.foundReports});

  factory SearchResponse.fromJson(Map<String, dynamic> json) {
    return SearchResponse(
      lostReports: (json['lost_reports'] as List)
          .map((e) => LostReport.fromJson(e))
          .toList(),
      foundReports: (json['found_reports'] as List)
          .map((e) => FoundReport.fromJson(e))
          .toList(),
    );
  }
}
