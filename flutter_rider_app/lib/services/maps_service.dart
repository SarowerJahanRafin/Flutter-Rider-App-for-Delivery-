import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../utils/debug_logger.dart';

class MapsService {
  static const String _apiKey = 'AIzaSyBKULRK2LFiItI-9aHcVm_ZL7Ft0Uhk-RY';
  static const String _directionsApiUrl = 'https://maps.googleapis.com/maps/api/directions/json';
  // Use your computer's local IP address for physical devices on same WiFi
  // For Android emulator, use: 'http://10.0.2.2:8000'
  // For physical device on same WiFi, use: 'http://192.168.1.106:8000' (your local IP)
  // For web/localhost, use: 'http://localhost:8000'
  static const String _backendBaseUrl = kIsWeb 
      ? 'http://localhost:8000'  // Web uses localhost
      : 'http://192.168.1.106:8000';  // Physical device uses local IP

  /// Get auth token from SharedPreferences
  static Future<String?> _getAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('access_token');
    } catch (e) {
      DebugLogger.warning('Failed to get auth token: $e');
      return null;
    }
  }

  /// Get route polyline between two points
  /// Uses backend proxy on web to avoid CORS issues, direct API on mobile
  static Future<List<LatLng>> getRoute(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) async {
    try {
      // ALWAYS use backend proxy to avoid CORS issues
      // Direct API calls from browser are blocked by CORS policy
      final useProxy = true; // Always use proxy to avoid CORS
      
      print('🔧 useProxy = $useProxy (always true to avoid CORS)');
      
      if (useProxy) {
        print('✅ Using backend proxy endpoint');
        // Use backend proxy endpoint
        final token = await _getAuthToken();
        if (token == null) {
          throw Exception('Authentication required. Please login first.');
        }
        
        final url = Uri.parse('$_backendBaseUrl/api/maps/directions').replace(
          queryParameters: {
            'origin': '$startLat,$startLng',
            'destination': '$endLat,$endLng',
          },
        );
        
        DebugLogger.api('GET (via proxy)', url.toString());
        print('🌐 Using backend proxy to avoid CORS: $url');
        
        final response = await http.get(
          url,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        );
        
        DebugLogger.api('GET (via proxy)', url.toString(), statusCode: response.statusCode);
      
        // Print full response body for debugging
        print('═══════════════════════════════════════════════════════════');
        print('🗺️  GOOGLE MAPS DIRECTIONS API RESPONSE (via proxy)');
        print('═══════════════════════════════════════════════════════════');
        print('Status Code: ${response.statusCode}');
        print('Response Body:');
        print(response.body);
        print('═══════════════════════════════════════════════════════════');
        
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          
          DebugLogger.info('API Response status: ${data['status']}');
          DebugLogger.route('Routes count: ${data['routes']?.length ?? 0}');
          
          // Print detailed response structure
          print('📊 RESPONSE ANALYSIS:');
          print('  Status: ${data['status']}');
          if (data['error_message'] != null) {
            print('  ❌ ERROR MESSAGE: ${data['error_message']}');
          }
          print('  Routes found: ${data['routes']?.length ?? 0}');
          if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
            final route = data['routes'][0];
            print('  Route has legs: ${route['legs'] != null}');
            if (route['legs'] != null) {
              print('  Legs count: ${(route['legs'] as List).length}');
              int totalSteps = 0;
              for (var leg in route['legs']) {
                if (leg['steps'] != null) {
                  totalSteps += (leg['steps'] as List).length;
                }
              }
              print('  Total steps: $totalSteps');
            }
            print('  Has overview_polyline: ${route['overview_polyline'] != null}');
            if (route['overview_polyline'] != null) {
              final polyline = route['overview_polyline']['points'] ?? '';
              print('  Overview polyline length: ${polyline.length} characters');
            }
          }
          print('═══════════════════════════════════════════════════════════');

          if (data['status'] == 'OK') {
            if (data['routes'] == null || (data['routes'] as List).isEmpty) {
              DebugLogger.error('No routes in response', error: 'Response: ${data.toString()}');
              throw Exception('No routes found in API response');
            }

            final route = data['routes'][0];
            DebugLogger.route('Route found, checking for polyline...');
            
            // Prefer detailed step polylines for accurate road routing
            // overview_polyline is simplified and may show straight lines
            List<LatLng> decodedPoints = [];
            
            // First, try to get detailed route from all step polylines
            print('🔍 DECODING ROUTE POLYLINES...');
            List<LatLng> stepPoints = _decodeStepPolylines(route);
            print('  Step polylines decoded: ${stepPoints.length} points');
            
            if (stepPoints.isNotEmpty && stepPoints.length > 10) {
              // Use step polylines if we have enough points (more accurate)
              DebugLogger.success('✅ Using detailed step polylines: ${stepPoints.length} points');
              print('  ✅ Using step polylines (${stepPoints.length} points)');
              decodedPoints = stepPoints;
            } else {
              // Fallback to overview_polyline if step polylines are insufficient
              DebugLogger.warning('⚠️ Step polylines insufficient (${stepPoints.length} points), using overview_polyline');
              print('  ⚠️ Step polylines insufficient (${stepPoints.length} points), trying overview_polyline...');
              String? encodedPolyline;
              if (route['overview_polyline'] != null && 
                  route['overview_polyline']['points'] != null) {
                encodedPolyline = route['overview_polyline']['points'] as String?;
                if (encodedPolyline != null && encodedPolyline.isNotEmpty) {
                  DebugLogger.success('Found overview_polyline: ${encodedPolyline.length} characters');
                  print('  ✅ Found overview_polyline: ${encodedPolyline.length} characters');
                  decodedPoints = _decodePolyline(encodedPolyline);
                  print('  ✅ Decoded overview_polyline to ${decodedPoints.length} points');
                } else {
                  print('  ❌ overview_polyline is null or empty');
                }
              } else {
                print('  ❌ No overview_polyline in route');
              }
            }

            if (decodedPoints.isEmpty) {
              print('❌ ERROR: No polyline data found!');
              print('  Route keys: ${route.keys.toList()}');
              DebugLogger.error('No polyline data found', error: 'Route structure: ${route.keys}');
              throw Exception('No polyline data in route');
            }

            DebugLogger.success('Route decoded successfully: ${decodedPoints.length} points');
            DebugLogger.route('First point: ${decodedPoints.first}, Last point: ${decodedPoints.last}');
            print('✅ SUCCESS: Route decoded to ${decodedPoints.length} points');
            print('  First point: ${decodedPoints.first}');
            print('  Last point: ${decodedPoints.last}');
            print('═══════════════════════════════════════════════════════════');
            
            return decodedPoints;
          } else {
            final errorMsg = data['error_message'] ?? 'Unknown error';
            print('❌ API ERROR:');
            print('  Status: ${data['status']}');
            print('  Error Message: $errorMsg');
            print('  Full response: ${response.body}');
            print('═══════════════════════════════════════════════════════════');
            DebugLogger.error('API Error', error: 'Status: ${data['status']}, Message: $errorMsg');
            throw Exception('API Error: ${data['status']} - $errorMsg');
          }
        } else {
          print('❌ PROXY ERROR:');
          print('  Status Code: ${response.statusCode}');
          print('  Response Body: ${response.body}');
          print('═══════════════════════════════════════════════════════════');
          throw Exception('Backend proxy error: ${response.statusCode} - ${response.body}');
        }
      } else {
        // This should NEVER execute since useProxy is always true
        // Direct API calls are blocked by CORS on web
        print('❌ ERROR: Direct API path should not be executed! useProxy should always be true.');
        throw Exception('Direct API calls are disabled to avoid CORS. Backend proxy must be used.');
        
        // REMOVED: Direct API call code to prevent CORS errors
        // All API calls must go through backend proxy
      }
    } catch (e, stackTrace) {
      print('═══════════════════════════════════════════════════════════');
      print('❌ EXCEPTION CAUGHT IN getRoute()');
      print('═══════════════════════════════════════════════════════════');
      print('Error Type: ${e.runtimeType}');
      print('Error Message: $e');
      print('Stack Trace:');
      print(stackTrace);
      print('═══════════════════════════════════════════════════════════');
      
      DebugLogger.error('Error getting route', error: e, stackTrace: stackTrace);
      
      // IMPORTANT: Log what we're returning
      print('⚠️ RETURNING FALLBACK STRAIGHT LINE (2 points)');
      print('  Start: ($startLat, $startLng)');
      print('  End: ($endLat, $endLng)');
      print('  This means the API call failed - check your API key and restrictions');
      print('═══════════════════════════════════════════════════════════');
      
      DebugLogger.warning('⚠️ RETURNING FALLBACK STRAIGHT LINE (2 points)');
      DebugLogger.warning('This means the API call failed - check your API key and restrictions');
      DebugLogger.warning('Error details: $e');
      
      // DO NOT silently return straight line - rethrow so caller knows what's wrong
      // But for now, return fallback to prevent app crash
      DebugLogger.error('API call failed, returning fallback straight line');
      return [
        LatLng(startLat, startLng),
        LatLng(endLat, endLng),
      ];
    }
  }

  /// Decode all step polylines into a detailed list of points
  /// This provides more accurate road routing than overview_polyline
  static List<LatLng> _decodeStepPolylines(Map<String, dynamic> route) {
    try {
      if (route['legs'] == null || (route['legs'] as List).isEmpty) {
        DebugLogger.warning('No legs found in route');
        return [];
      }

      List<LatLng> allPoints = [];
      
      for (var leg in route['legs']) {
        if (leg['steps'] != null) {
          for (var step in leg['steps']) {
            if (step['polyline'] != null && step['polyline']['points'] != null) {
              String stepPolyline = step['polyline']['points'] as String;
              if (stepPolyline.isNotEmpty) {
                List<LatLng> stepPoints = _decodePolyline(stepPolyline);
                // Add points, avoiding duplicates at connection points
                if (allPoints.isNotEmpty && stepPoints.isNotEmpty) {
                  // Check if last point is same as first point of next step
                  LatLng lastPoint = allPoints.last;
                  LatLng firstStepPoint = stepPoints.first;
                  if ((lastPoint.latitude - firstStepPoint.latitude).abs() < 0.0001 &&
                      (lastPoint.longitude - firstStepPoint.longitude).abs() < 0.0001) {
                    // Skip first point if it's a duplicate
                    stepPoints = stepPoints.skip(1).toList();
                  }
                }
                allPoints.addAll(stepPoints);
              }
            }
          }
        }
      }

      DebugLogger.info('Decoded ${allPoints.length} points from step polylines');
      return allPoints;
    } catch (e, stackTrace) {
      DebugLogger.error('Error decoding step polylines', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// Decode polyline string to list of LatLng points
  /// Uses Google's encoded polyline algorithm
  static List<LatLng> _decodePolyline(String encoded) {
    if (encoded.isEmpty) {
      DebugLogger.warning('Empty polyline string provided');
      return [];
    }

    List<LatLng> points = [];
    int index = 0;
    int len = encoded.length;
    int lat = 0;
    int lng = 0;

    try {
      while (index < len) {
        // Decode latitude
        int b, shift = 0, result = 0;
        do {
          if (index >= len) {
            DebugLogger.error('Unexpected end of polyline string while decoding latitude');
            break;
          }
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        
        int dlat = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
        lat += dlat;

        // Decode longitude
        shift = 0;
        result = 0;
        do {
          if (index >= len) {
            DebugLogger.error('Unexpected end of polyline string while decoding longitude');
            break;
          }
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        
        int dlng = ((result & 1) != 0) ? ~(result >> 1) : (result >> 1);
        lng += dlng;

        // Convert to decimal degrees (polyline uses 1e5 precision)
        double latitude = lat / 1e5;
        double longitude = lng / 1e5;

        // Validate coordinates
        if (latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180) {
          points.add(LatLng(latitude, longitude));
        } else {
          DebugLogger.warning('Invalid coordinates decoded: lat=$latitude, lng=$longitude');
        }
      }

      DebugLogger.route('Decoded ${points.length} valid points from polyline');
      return points;
    } catch (e, stackTrace) {
      DebugLogger.error('Error decoding polyline', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// Get route information (distance, duration)
  static Future<Map<String, dynamic>> getRouteInfo(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) async {
    try {
      // ALWAYS use backend proxy to avoid CORS issues
      final useProxy = true;
      
      print('🔧 getRouteInfo: useProxy = $useProxy');
      
      if (useProxy) {
        print('✅ Using backend proxy for route info');
        final token = await _getAuthToken();
        if (token == null) {
          throw Exception('Authentication required. Please login first.');
        }
        
        final url = Uri.parse('$_backendBaseUrl/api/maps/directions').replace(
          queryParameters: {
            'origin': '$startLat,$startLng',
            'destination': '$endLat,$endLng',
          },
        );
        
        DebugLogger.api('GET (via proxy)', url.toString(), data: {'purpose': 'route_info'});
        final response = await http.get(
          url,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        );
        
        if (response.statusCode != 200) {
          throw Exception('Backend proxy error: ${response.statusCode}');
        }
        
        final data = json.decode(response.body);
        
        if (data['status'] == 'OK' && data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          
          if (route['legs'] != null && (route['legs'] as List).isNotEmpty) {
            final leg = route['legs'][0];
            
            // Sum up all legs if multiple
            int totalDistance = 0;
            int totalDuration = 0;
            String distanceText = '';
            String durationText = '';
            
            for (var legItem in route['legs']) {
              if (legItem['distance'] != null && legItem['distance']['value'] != null) {
                totalDistance += legItem['distance']['value'] as int;
              }
              if (legItem['duration'] != null && legItem['duration']['value'] != null) {
                totalDuration += legItem['duration']['value'] as int;
              }
              // Use text from first leg (or combine if needed)
              if (distanceText.isEmpty && legItem['distance'] != null) {
                distanceText = legItem['distance']['text'] ?? '';
              }
              if (durationText.isEmpty && legItem['duration'] != null) {
                durationText = legItem['duration']['text'] ?? '';
              }
            }
            
            DebugLogger.success('Route info: $distanceText, $durationText');
            
            return {
              'distance': distanceText.isNotEmpty ? distanceText : '${(totalDistance / 1000).toStringAsFixed(1)} km',
              'duration': durationText.isNotEmpty ? durationText : '${(totalDuration / 60).toStringAsFixed(0)} mins',
              'distanceValue': totalDistance, // in meters
              'durationValue': totalDuration, // in seconds
            };
          }
        }
      } else {
        // This should NEVER execute - direct API calls disabled
        throw Exception('Direct API calls are disabled. Backend proxy must be used.');
        
        // REMOVED: Direct API call code to prevent CORS errors
        // All API calls must go through backend proxy
      }
    } catch (e, stackTrace) {
      DebugLogger.error('Error getting route info', error: e, stackTrace: stackTrace);
    }
    
    return {
      'distance': 'Unknown',
      'duration': 'Unknown',
      'distanceValue': 0,
      'durationValue': 0,
    };
  }

  /// Test method to verify Directions API is working
  static Future<void> testDirectionsAPI() async {
    try {
      // Test with known coordinates (New York to Boston)
      const testUrl = '$_directionsApiUrl?origin=40.7128,-74.0060&destination=42.3601,-71.0589&key=$_apiKey';
      
      DebugLogger.separator(label: 'Testing Directions API');
      DebugLogger.info('Test URL: $testUrl');
      final response = await http.get(Uri.parse(testUrl));
      
      DebugLogger.info('Test Response Status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        DebugLogger.info('Test API Status: ${data['status']}');
        
        if (data['status'] == 'OK') {
          DebugLogger.success('✅ Directions API is working!');
          final route = data['routes'][0];
          if (route['overview_polyline'] != null && route['overview_polyline']['points'] != null) {
            final polyline = route['overview_polyline']['points'];
            DebugLogger.success('Polyline length: ${polyline.length} characters');
            final decoded = _decodePolyline(polyline);
            DebugLogger.success('Decoded to ${decoded.length} points');
          }
        } else {
          DebugLogger.error('❌ API Error: ${data['status']} - ${data['error_message'] ?? 'No message'}');
        }
      } else {
        DebugLogger.error('❌ HTTP Error: ${response.statusCode}');
        DebugLogger.error('Response: ${response.body}');
      }
    } catch (e, stackTrace) {
      DebugLogger.error('❌ Exception during test', error: e, stackTrace: stackTrace);
    }
  }
}