import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class ApiService extends ChangeNotifier {
  // Use your computer's local IP address for physical devices on same WiFi
  // Find it with: ipconfig (Windows) or ifconfig (Mac/Linux)
  // For Android emulator, use: 'http://10.0.2.2:8000'
  // For physical device on same WiFi, use: 'http://192.168.1.106:8000' (your local IP)
  // For web/localhost, use: 'http://localhost:8000'
  static const String baseUrl = kIsWeb 
      ? 'http://localhost:8000'  // Web uses localhost
      : 'http://192.168.1.106:8000';  // Physical device uses local IP
  
  String? _token;
  
  String? get token => _token;
  
  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token');
    notifyListeners();
  }
  
  Future<void> saveToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
    notifyListeners();
  }
  
  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    notifyListeners();
  }
  
  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };
  
  // Auth endpoints
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: _headers,
        body: jsonEncode({'email': email, 'password': password}),
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await saveToken(data['access_token']);
        return data;
      } else {
        // Try to parse error message from response
        String errorMessage = 'Login failed. Please check your credentials.';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          } else if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          }
        } catch (e) {
          // If parsing fails, use the response body as error message
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        throw Exception(errorMessage);
      }
    } catch (e) {
      // Re-throw with better error message
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      throw Exception('Network error: ${e.toString()}');
    }
  }
  
  Future<Map<String, dynamic>> signup(String email, String password, String fullName) async {
    try {
      final url = Uri.parse('$baseUrl/auth/signup');
      final body = jsonEncode({
        'email': email,
        'password': password,
        'full_name': fullName,
      });
      
      if (kDebugMode) {
        print('Signup request to: $url');
        print('Signup body: ${body.replaceAll(password, '***')}');
      }
      
      final response = await http.post(
        url,
        headers: _headers,
        body: body,
      );
      
      if (kDebugMode) {
        print('Signup response status: ${response.statusCode}');
        print('Signup response body: ${response.body}');
      }
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await saveToken(data['access_token']);
        return data;
      } else {
        // Try to parse error message from response
        String errorMessage = 'Signup failed. Please try again.';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          } else if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          }
        } catch (e) {
          // If parsing fails, use the response body as error message
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        throw Exception(errorMessage);
      }
    } on http.ClientException catch (e) {
      // Network/connection errors
      if (kDebugMode) {
        print('Network error during signup: $e');
      }
      throw Exception('Unable to connect to server. Please check your internet connection and ensure the backend is running at $baseUrl');
    } catch (e) {
      // Re-throw with better error message
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      if (kDebugMode) {
        print('Signup error: $e');
      }
      throw Exception('Signup failed: ${e.toString()}');
    }
  }
  
  Future<void> logout() async {
    if (_token != null) {
      try {
        await http.post(
          Uri.parse('$baseUrl/auth/logout'),
          headers: _headers,
        );
      } catch (e) {
        // Ignore errors on logout
      }
    }
    await clearToken();
  }
  
  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/auth/profile'),
        headers: _headers,
      );
      
      if (kDebugMode) {
        print('Profile response status: ${response.statusCode}');
        print('Profile response body: ${response.body}');
      }
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (kDebugMode) {
          print('Profile data: $data');
        }
        return data;
      } else {
        // Try to parse error message
        String errorMessage = 'Failed to get profile';
        try {
          final errorData = jsonDecode(response.body);
          errorMessage = errorData['detail'] ?? errorData['message'] ?? errorMessage;
        } catch (e) {
          errorMessage = response.body;
        }
        throw Exception(errorMessage);
      }
    } on http.ClientException catch (e) {
      if (kDebugMode) {
        print('Network error getting profile: $e');
      }
      throw Exception('Unable to connect to server. Please check your internet connection and ensure the backend is running at $baseUrl');
    } catch (e) {
      if (kDebugMode) {
        print('Profile error: $e');
      }
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      throw Exception('Failed to get profile: ${e.toString()}');
    }
  }
  
  // Order endpoints
  Future<List<dynamic>> getOrders({String? status, String? riderId}) async {
    String url = '$baseUrl/orders?';
    if (status != null) url += 'status=$status&';
    if (riderId != null) url += 'rider_id=$riderId&';
    
    final response = await http.get(
      Uri.parse(url),
      headers: _headers,
    );
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get orders: ${response.body}');
    }
  }
  
  Future<Map<String, dynamic>> getOrder(String orderId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/orders/$orderId'),
      headers: _headers,
    );
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get order: ${response.body}');
    }
  }
  
  Future<Map<String, dynamic>> acceptOrder(String orderId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/orders/$orderId/accept'),
        headers: _headers,
      );
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        // Try to parse error message
        String errorMessage = 'Failed to accept order';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          } else if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          }
        } catch (e) {
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        throw Exception(errorMessage);
      }
    } on http.ClientException catch (e) {
      throw Exception('Unable to connect to server. Please check your internet connection.');
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      throw Exception('Failed to accept order: ${e.toString()}');
    }
  }
  
  Future<Map<String, dynamic>> rejectOrder(String orderId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/orders/$orderId/reject'),
        headers: _headers,
      );
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        // Try to parse error message
        String errorMessage = 'Failed to reject order';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          } else if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          }
        } catch (e) {
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        throw Exception(errorMessage);
      }
    } on http.ClientException catch (e) {
      throw Exception('Unable to connect to server. Please check your internet connection.');
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      throw Exception('Failed to reject order: ${e.toString()}');
    }
  }
  
  Future<Map<String, dynamic>> updateOrderStatus(String orderId, String status) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/orders/$orderId/status'),
        headers: _headers,
        body: jsonEncode({'status': status}),
      );
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        // Try to parse error message
        String errorMessage = 'Failed to update order status';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          } else if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          }
        } catch (e) {
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        throw Exception(errorMessage);
      }
    } on http.ClientException catch (e) {
      throw Exception('Unable to connect to server. Please check your internet connection.');
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        throw e;
      }
      throw Exception('Failed to update order status: ${e.toString()}');
    }
  }

  // Availability endpoints
  Future<Map<String, dynamic>> toggleAvailability(bool isAvailable) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/availability'),
      headers: _headers,
      body: jsonEncode({'is_available': isAvailable}),
    );
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to toggle availability: ${response.body}');
    }
  }

  // Statistics endpoints
  Future<Map<String, dynamic>> getRiderStatistics() async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/statistics'),
      headers: _headers,
    );
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get statistics: ${response.body}');
    }
  }
}

