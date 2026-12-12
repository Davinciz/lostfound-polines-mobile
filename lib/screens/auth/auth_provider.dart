import 'dart:async';

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../../api/api_client.dart';
import '../../models/auth_response.dart';
import '../../models/user.dart';
import '../../services/google_sign_in_service.dart';
import '../../utils/api_error.dart';

abstract interface class AuthSessionLifecycle {
  Future<void> endSession();
  void invalidateSession();
}

class AuthProvider extends ChangeNotifier {
  final ApiClient _apiClient;
  User? _user;
  bool _isLoading = false;
  String? _error;
  bool _hasNetworkError = false;
  final _sessionLifecycles = <AuthSessionLifecycle>{};
  Future<void>? _logoutFuture;
  bool _isLoggingOut = false;
  bool _isReplacingSession = false;
  bool _disposed = false;
  int _authRevision = 0;
  Future<void> _profileCacheWrite = Future<void>.value();

  AuthProvider(this._apiClient);

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasNetworkError => _hasNetworkError;
  bool get isAuthenticated => _user != null;
  bool get isLoggingOut => _isLoggingOut;
  int get sessionRevision => _authRevision;

  bool isSessionActive(int revision) =>
      revision == _authRevision &&
      _user != null &&
      !_isLoggingOut &&
      !_isReplacingSession;

  Future<bool> saveUserForSession(User user, int revision) {
    final write = _profileCacheWrite.then((_) async {
      if (!isSessionActive(revision)) return false;
      await _apiClient.saveCachedUser(user);
      return isSessionActive(revision);
    });
    _profileCacheWrite = write.then<void>((_) {}, onError: (_) {});
    return write;
  }

  void attachSessionLifecycle(AuthSessionLifecycle lifecycle) {
    _sessionLifecycles.add(lifecycle);
  }

  void detachSessionLifecycle(AuthSessionLifecycle lifecycle) {
    _sessionLifecycles.remove(lifecycle);
  }

  void _invalidateSession() {
    for (final lifecycle in _sessionLifecycles.toList()) {
      lifecycle.invalidateSession();
    }
  }

  Future<void> checkAuth() async {
    if (_isLoading || _isLoggingOut || _isReplacingSession) return;
    final revision = _authRevision;
    User? cachedUser;
    _isLoading = true;
    _error = null;
    _hasNetworkError = false;
    notifyListeners();

    try {
      final isAuth = await _apiClient.isAuthenticated();
      if (revision != _authRevision) return;
      if (!isAuth) {
        _user = null;
        return;
      }
      cachedUser = await _apiClient.getCachedUser();
      if (revision != _authRevision) return;
      final user = await _apiClient.me();
      if (revision != _authRevision) return;
      _user = user;
      try {
        await saveUserForSession(user, revision);
      } catch (_) {
        // Keep the server profile if the offline cache cannot be written.
      }
    } on DioException catch (e) {
      if (revision == _authRevision) {
        if (isNetworkError(e)) {
          _user = cachedUser;
          _hasNetworkError = true;
          _error =
              'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.';
        } else if (e.response?.statusCode == 401) {
          forceLogout();
        } else {
          _user = cachedUser;
          _error = apiErrorMessage(e);
        }
      }
    } catch (e) {
      if (revision == _authRevision) _error = _getErrorMessage(e);
    } finally {
      if (revision == _authRevision) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<AuthResponse> googleLogin(String idToken) async {
    await _logoutFuture;
    _authRevision++;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _profileCacheWrite;
      final response = await _apiClient.googleLogin(
        idToken,
        beforeSavingSession: (user) {
          if (_user != null && _user!.id != user.id) {
            _isReplacingSession = true;
            _invalidateSession();
          }
        },
      );
      _user = response.user;
      _isReplacingSession = false;
      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isReplacingSession = false;
      _isLoading = false;
      _error = _getErrorMessage(e);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() => _logout();

  Future<void> logoutWithGoogle(GoogleSignInService googleService) =>
      _logout(signOut: googleService.signOut);

  Future<void> _logout({
    Future<void> Function()? signOut,
    bool localOnly = false,
    bool storageCleared = false,
  }) {
    final existing = _logoutFuture;
    if (existing != null) return existing;
    final completion = Completer<void>();
    _logoutFuture = completion.future;
    _isLoggingOut = true;
    final revision = ++_authRevision;
    Future<void> cleanup;
    if (localOnly) {
      _invalidateSession();
      _user = null;
      _isLoading = false;
      cleanup = Future<void>.value();
    } else {
      cleanup = Future.wait<void>([
        for (final lifecycle in _sessionLifecycles.toList())
          Future<void>.sync(lifecycle.endSession),
      ]);
    }
    notifyListeners();
    unawaited(() async {
      try {
        try {
          await cleanup;
        } catch (_) {
          // Service cleanup is best effort.
        }
        if (revision != _authRevision) return;
        try {
          await signOut?.call();
        } catch (_) {
          // Google sign-out failure must not block local logout.
        }
        if (revision != _authRevision) return;
        try {
          await _profileCacheWrite;
          if (!storageCleared) await _apiClient.logout();
        } catch (_) {
          // Still clear in-memory auth if local storage is unavailable.
        }
      } finally {
        if (revision == _authRevision) {
          _user = null;
          _isLoading = false;
          _isLoggingOut = false;
          if (!_disposed) notifyListeners();
        }
        _logoutFuture = null;
        completion.complete();
      }
    }());
    return completion.future;
  }

  void updateUser(User user) {
    final previousUserId = _user?.id;
    if (_user?.id != user.id) {
      _authRevision++;
      _isLoading = false;
    }
    if (previousUserId != null && previousUserId != user.id) {
      _invalidateSession();
      unawaited(_apiClient.discardChatPhotos());
    }
    _isLoggingOut = false;
    _user = user;
    notifyListeners();
  }

  /// Dipanggil interceptor saat 401 — reset state tanpa memanggil API.
  void forceLogout({bool storageCleared = false}) {
    if (_logoutFuture != null) {
      _user = null;
      notifyListeners();
      return;
    }
    unawaited(_logout(localOnly: true, storageCleared: storageCleared));
  }

  String _getErrorMessage(Object e) => apiErrorMessage(e);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class AuthScoped extends InheritedWidget {
  final AuthProvider provider;

  const AuthScoped({super.key, required this.provider, required super.child});

  static AuthProvider of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AuthScoped>()!.provider;
  }

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}
