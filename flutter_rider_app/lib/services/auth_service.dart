import 'package:flutter/foundation.dart';
import 'api_service.dart';

class AuthService extends ChangeNotifier {
  final ApiService _apiService;
  bool _disposed = false;
  
  AuthService(this._apiService);
  
  bool _isAuthenticated = false;
  Map<String, dynamic>? _user;
  
  bool get isAuthenticated => _isAuthenticated;
  Map<String, dynamic>? get user => _user;
  
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
  
  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }
  
  Future<void> checkAuth() async {
    await _apiService.loadToken();
    
    if (_apiService.token != null) {
      try {
        _user = await _apiService.getProfile();
        _isAuthenticated = true;
        _safeNotifyListeners();
      } catch (e) {
        _isAuthenticated = false;
        _user = null;
        await _apiService.clearToken();
        _safeNotifyListeners();
      }
    } else {
      _isAuthenticated = false;
      _user = null;
      _safeNotifyListeners();
    }
  }
  
  Future<bool> login(String email, String password) async {
    try {
      _lastError = null;
      final response = await _apiService.login(email, password);
      // Store user from response, but also fetch full profile
      _user = response['user'];
      _isAuthenticated = true;
      
      // Fetch full profile to get all user data
      if (!_disposed) {
        try {
          _user = await _apiService.getProfile();
        } catch (e) {
          // If profile fetch fails, use the user data from login response
          print('Warning: Failed to fetch full profile after login: $e');
        }
      }
      
      if (!_disposed) {
        _safeNotifyListeners();
      }
      return true;
    } catch (e) {
      if (_disposed) return false;
      
      _isAuthenticated = false;
      _user = null;
      // Extract error message from exception
      String errorMsg = e.toString();
      if (errorMsg.contains('Exception: ')) {
        errorMsg = errorMsg.replaceFirst('Exception: ', '');
      }
      _lastError = errorMsg;
      _safeNotifyListeners();
      return false;
    }
  }
  
  String? _lastError;
  String? get lastError => _lastError;

  Future<bool> signup(String email, String password, String fullName) async {
    try {
      _lastError = null;
      final response = await _apiService.signup(email, password, fullName);
      // Store user from response, but also fetch full profile
      _user = response['user'];
      _isAuthenticated = true;
      
      // Wait a moment for profile to be created, then fetch full profile
      if (!_disposed) {
        await Future.delayed(const Duration(milliseconds: 500));
        try {
          _user = await _apiService.getProfile();
        } catch (e) {
          // If profile fetch fails, use the user data from signup response
          print('Warning: Failed to fetch full profile after signup: $e');
        }
      }
      
      if (!_disposed) {
        _safeNotifyListeners();
      }
      return true;
    } catch (e) {
      if (_disposed) return false;
      
      _isAuthenticated = false;
      _user = null;
      // Extract error message from exception
      String errorMsg = e.toString();
      if (errorMsg.contains('Exception: ')) {
        errorMsg = errorMsg.replaceFirst('Exception: ', '');
      }
      _lastError = errorMsg;
      _safeNotifyListeners();
      return false;
    }
  }
  
  Future<void> logout() async {
    if (_disposed) return;
    
    await _apiService.logout();
    if (!_disposed) {
      _isAuthenticated = false;
      _user = null;
      _safeNotifyListeners();
    }
  }
}

