import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../models/auth_response.dart';
import '../../models/user.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../home/main_tab_screen.dart';
import '../profil/profil_screen.dart';

class AuthProvider extends ChangeNotifier {
  final ApiClient _apiClient;
  User? _user;
  bool _isLoading = false;
  String? _error;

  AuthProvider(this._apiClient);

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;

  Future<void> checkAuth() async {
    _isLoading = true;
    notifyListeners();

    try {
      final isAuth = await _apiClient.isAuthenticated();
      if (isAuth) {
        _user = await _apiClient.getCachedUser();
      }
    } catch (e) {
      // Not authenticated
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthResponse> login(String nim, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiClient.login(nim, password);
      _user = response.user;
      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      _error = _getErrorMessage(e);
      notifyListeners();
      rethrow;
    }
  }

  Future<AuthResponse> register({
    required String nim,
    required String name,
    required String password,
    String? email,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiClient.register(
        nim: nim,
        name: name,
        password: password,
        email: email,
      );
      _user = response.user;
      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      _error = _getErrorMessage(e);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    await _apiClient.logout();
    _user = null;
    notifyListeners();
  }

  void updateUser(User user) {
    _user = user;
    notifyListeners();
  }

  String _getErrorMessage(dynamic e) {
    if (e is Exception) {
      return e.toString();
    }
    return 'Terjadi kesalahan. Silakan coba lagi.';
  }
}

class AuthScoped extends InheritedWidget {
  final AuthProvider provider;

  const AuthScoped({
    super.key,
    required this.provider,
    required super.child,
  });

  static AuthProvider of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AuthScoped>()!.provider;
  }

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}
