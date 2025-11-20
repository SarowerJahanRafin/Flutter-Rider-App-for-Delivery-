import 'package:flutter/foundation.dart';

class DebugLogger {
  static const String _tag = '[RiderApp]';
  
  /// Log general information
  static void info(String message, {String? tag}) {
    if (kDebugMode) {
      print('${tag ?? _tag} ℹ️ $message');
    }
  }
  
  /// Log success messages
  static void success(String message, {String? tag}) {
    if (kDebugMode) {
      print('${tag ?? _tag} ✅ $message');
    }
  }
  
  /// Log warnings
  static void warning(String message, {String? tag}) {
    if (kDebugMode) {
      print('${tag ?? _tag} ⚠️ $message');
    }
  }
  
  /// Log errors with optional stack trace
  static void error(String message, {Object? error, StackTrace? stackTrace, String? tag}) {
    if (kDebugMode) {
      print('${tag ?? _tag} ❌ ERROR: $message');
      if (error != null) {
        print('${tag ?? _tag} ❌ Error details: $error');
      }
      if (stackTrace != null) {
        print('${tag ?? _tag} ❌ Stack trace: $stackTrace');
      }
    }
  }
  
  /// Log API calls
  static void api(String method, String url, {Map<String, dynamic>? data, int? statusCode}) {
    if (kDebugMode) {
      print('${_tag} 🌐 API $method: $url');
      if (data != null) {
        print('${_tag} 🌐 Request data: $data');
      }
      if (statusCode != null) {
        print('${_tag} 🌐 Response status: $statusCode');
      }
    }
  }
  
  /// Log map-related operations
  static void map(String message) {
    if (kDebugMode) {
      print('${_tag} 🗺️ MAP: $message');
    }
  }
  
  /// Log route-related operations
  static void route(String message) {
    if (kDebugMode) {
      print('${_tag} 🛣️ ROUTE: $message');
    }
  }
  
  /// Log state changes
  static void state(String message) {
    if (kDebugMode) {
      print('${_tag} 🔄 STATE: $message');
    }
  }
  
  /// Log with separator for better readability
  static void separator({String? label}) {
    if (kDebugMode) {
      print('${_tag} ${"=" * 60}');
      if (label != null) {
        print('${_tag} $label');
        print('${_tag} ${"=" * 60}');
      }
    }
  }
}

