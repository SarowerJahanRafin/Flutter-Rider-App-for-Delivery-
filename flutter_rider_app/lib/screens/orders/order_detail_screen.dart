import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../../services/maps_service.dart';
import '../../utils/debug_logger.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'order_status_progress.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> with TickerProviderStateMixin {
  Map<String, dynamic>? _order;
  bool _isLoading = true;
  GoogleMapController? _mapController;
  bool _isAccepting = false;
  bool _isRejecting = false;
  bool _isUpdatingStatus = false;
  String? _updatingStatusType;
  late AnimationController _successAnimationController;
  late AnimationController _pulseAnimationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseAnimation;
  
  // Route data
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};
  List<LatLng> _routePoints = [];
  bool _isLoadingRoute = false;
  Map<String, dynamic>? _routeInfo;
  bool _mapInitialized = false;
  BitmapDescriptor? _pickupMarkerIcon;
  BitmapDescriptor? _deliveryMarkerIcon;
  String? _routeError;

  @override
  void initState() {
    super.initState();
    _createCustomMarkers();
    _loadOrder();
    
    // Test the Directions API
    // Removed testDirectionsAPI call - not needed in production
    // MapsService.testDirectionsAPI();
    
    // Animation controllers
    _successAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _pulseAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);
    
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _successAnimationController,
        curve: Curves.elasticOut,
      ),
    );
    
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(
        parent: _pulseAnimationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  // Create custom marker icons with labels
  Future<void> _createCustomMarkers() async {
    try {
      _pickupMarkerIcon = await _createMarkerIcon(
        color: Colors.orange,
        label: 'P',
        textColor: Colors.white,
      );
      _deliveryMarkerIcon = await _createMarkerIcon(
        color: Colors.blue,
        label: 'D',
        textColor: Colors.white,
      );
      DebugLogger.success('Custom marker icons created successfully');
    } catch (e, stackTrace) {
      DebugLogger.error('Error creating custom markers', error: e, stackTrace: stackTrace);
      // Fallback to default markers
      _pickupMarkerIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
      _deliveryMarkerIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    }
  }

  // Helper method to create custom marker icon with text
  Future<BitmapDescriptor> _createMarkerIcon({
    required Color color,
    required String label,
    required Color textColor,
  }) async {
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    
    // Half size markers
    const double size = 50.0;
    const double radius = 17.5;
    
    // Draw circle background
    final Paint circlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(size / 2, size / 2), radius, circlePaint);
    
    // Draw white border
    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset(size / 2, size / 2), radius, borderPaint);
    
    // Draw text label
    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: textColor,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        (size - textPainter.width) / 2,
        (size - textPainter.height) / 2,
      ),
    );
    
    // Draw pin point at bottom
    final Path pinPath = Path();
    pinPath.moveTo(size / 2, size / 2 + radius);
    pinPath.lineTo(size / 2 - 4, size);
    pinPath.lineTo(size / 2 + 4, size);
    pinPath.close();
    canvas.drawPath(pinPath, circlePaint);
    canvas.drawPath(pinPath, borderPaint);

    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final uint8List = byteData!.buffer.asUint8List();

    return BitmapDescriptor.fromBytes(uint8List);
  }

  @override
  void dispose() {
    _successAnimationController.dispose();
    _pulseAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadOrder() async {
    try {
      DebugLogger.separator(label: 'Loading Order');
      DebugLogger.info('Order ID: ${widget.orderId}');
      final apiService = Provider.of<ApiService>(context, listen: false);
      final order = await apiService.getOrder(widget.orderId);
      DebugLogger.success('Order loaded: ${order['id']}');
      DebugLogger.info('Source coordinates: ${order['source_latitude']}, ${order['source_longitude']}');
      DebugLogger.info('Destination coordinates: ${order['destination_latitude']}, ${order['destination_longitude']}');
      
      setState(() {
        _order = order;
        _isLoading = false;
      });
      
      // Load route if coordinates are available
      if (order['source_latitude'] != null && 
          order['source_longitude'] != null &&
          order['destination_latitude'] != null &&
          order['destination_longitude'] != null) {
        // Parse coordinates - they might be strings or doubles
        double? sourceLat;
        double? sourceLng;
        double? destLat;
        double? destLng;
        
        // Parse source latitude
        if (order['source_latitude'] is String) {
          sourceLat = double.tryParse(order['source_latitude']);
          DebugLogger.info('Parsed source_lat from String: $sourceLat');
        } else if (order['source_latitude'] is num) {
          sourceLat = (order['source_latitude'] as num).toDouble();
          DebugLogger.info('Parsed source_lat from num: $sourceLat');
        }
        
        // Parse source longitude
        if (order['source_longitude'] is String) {
          sourceLng = double.tryParse(order['source_longitude']);
          DebugLogger.info('Parsed source_lng from String: $sourceLng');
        } else if (order['source_longitude'] is num) {
          sourceLng = (order['source_longitude'] as num).toDouble();
          DebugLogger.info('Parsed source_lng from num: $sourceLng');
        }
        
        // Parse destination latitude
        if (order['destination_latitude'] is String) {
          destLat = double.tryParse(order['destination_latitude']);
          DebugLogger.info('Parsed dest_lat from String: $destLat');
        } else if (order['destination_latitude'] is num) {
          destLat = (order['destination_latitude'] as num).toDouble();
          DebugLogger.info('Parsed dest_lat from num: $destLat');
        }
        
        // Parse destination longitude
        if (order['destination_longitude'] is String) {
          destLng = double.tryParse(order['destination_longitude']);
          DebugLogger.info('Parsed dest_lng from String: $destLng');
        } else if (order['destination_longitude'] is num) {
          destLng = (order['destination_longitude'] as num).toDouble();
          DebugLogger.info('Parsed dest_lng from num: $destLng');
        }
        
        if (sourceLat != null && sourceLng != null && destLat != null && destLng != null) {
          DebugLogger.success('All coordinates parsed successfully');
          DebugLogger.route('Loading route from ($sourceLat, $sourceLng) to ($destLat, $destLng)');
          await _loadRoute(sourceLat, sourceLng, destLat, destLng);
        } else {
          DebugLogger.error('Failed to parse coordinates', error: 'sourceLat=$sourceLat, sourceLng=$sourceLng, destLat=$destLat, destLng=$destLng');
        }
      } else {
        DebugLogger.error('Missing coordinates in order data');
      }
    } catch (e, stackTrace) {
      DebugLogger.error('Error loading order', error: e, stackTrace: stackTrace);
      setState(() => _isLoading = false);
      if (mounted) {
        _showErrorSnackBar('Error loading order: ${e.toString().replaceAll('Exception: ', '')}');
      }
    }
  }

  Future<void> _loadRoute(
    double sourceLat,
    double sourceLng,
    double destLat,
    double destLng,
  ) async {
    if (!mounted) return;
    
    print('═══════════════════════════════════════════════════════════');
    print('🗺️  LOADING ROUTE IN ORDER DETAIL SCREEN');
    print('═══════════════════════════════════════════════════════════');
    print('Source: ($sourceLat, $sourceLng)');
    print('Destination: ($destLat, $destLng)');
    print('═══════════════════════════════════════════════════════════');
    
    DebugLogger.separator(label: 'Loading Route');
    DebugLogger.route('Source: ($sourceLat, $sourceLng), Destination: ($destLat, $destLng)');
    
    setState(() {
      _isLoadingRoute = true;
      _routeError = null; // Clear previous errors
    });
    
    try {
      DebugLogger.api('GET', 'Directions API', data: {
        'origin': '$sourceLat,$sourceLng',
        'destination': '$destLat,$destLng'
      });
      
      print('📞 Calling MapsService.getRoute()...');
      // Get route points
      final routePoints = await MapsService.getRoute(
        sourceLat,
        sourceLng,
        destLat,
        destLng,
      );
      
      print('✅ MapsService.getRoute() returned ${routePoints.length} points');
      DebugLogger.success('Route points received: ${routePoints.length} points');
      
      // Check if we got a fallback straight line (only 2 points)
      if (routePoints.length == 2) {
        DebugLogger.warning('⚠️ WARNING: Only 2 points returned - likely a fallback straight line!');
        if (mounted) {
          setState(() {
            _routeError = 'Could not fetch route from Google Maps API. Showing straight line. Check API key and restrictions.';
          });
        }
      }
      
      // Verify the points are actually different and form a route
      if (routePoints.length >= 2) {
        final firstPoint = routePoints.first;
        final lastPoint = routePoints.last;
        DebugLogger.route('Route: ${firstPoint.latitude},${firstPoint.longitude} -> ${lastPoint.latitude},${lastPoint.longitude}');
        DebugLogger.route('Route has ${routePoints.length} points (expected > 2 for actual road route)');
      }
      
      // Get route info (distance, duration)
      final routeInfo = await MapsService.getRouteInfo(
        sourceLat,
        sourceLng,
        destLat,
        destLng,
      );
      DebugLogger.info('Route info: $routeInfo');
      
      // Create markers with very distinct visual styles
      DebugLogger.map('Creating markers...');
      
      // Ensure custom markers are created
      if (_pickupMarkerIcon == null || _deliveryMarkerIcon == null) {
        await _createCustomMarkers();
      }
      
      // Source marker - Orange with "P" label for PICKUP
      final sourceMarker = Marker(
        markerId: const MarkerId('source'),
        position: LatLng(sourceLat, sourceLng),
        infoWindow: InfoWindow(
          title: '📍 PICKUP - Restaurant',
          snippet: _order?['restaurant_name'] ?? 'Pickup Location',
        ),
        icon: _pickupMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        anchor: const Offset(0.5, 1.0), // Bottom center anchor
        zIndex: 2, // Higher z-index to appear on top
      );
      
      // Destination marker - Blue with "D" label for DELIVERY
      final destinationMarker = Marker(
        markerId: const MarkerId('destination'),
        position: LatLng(destLat, destLng),
        infoWindow: InfoWindow(
          title: '🏁 DELIVERY - Destination',
          snippet: _order?['destination_address'] ?? 'Drop-off Location',
        ),
        icon: _deliveryMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        anchor: const Offset(0.5, 1.0), // Bottom center anchor
        zIndex: 1, // Lower z-index
      );
      
      final markers = {
        sourceMarker,
        destinationMarker,
      };
      
      // Create polyline with better visibility
      final polyline = Polyline(
        polylineId: const PolylineId('route'),
        points: routePoints,
        color: const Color(0xFF2196F3), // Material Blue
        width: 6,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        patterns: [], // Remove any dash patterns
        geodesic: true, // CRITICAL: Makes line follow roads and Earth's curvature
        jointType: JointType.round,
      );
      
      DebugLogger.route('Polyline created with ${routePoints.length} points, geodesic: true');
      
      if (mounted) {
        DebugLogger.success('Setting state with route data: ${markers.length} markers, 1 polyline');
        setState(() {
          _routePoints = routePoints;
          _markers = markers;
          _polylines = {polyline};
          _routeInfo = routeInfo;
          _isLoadingRoute = false;
        });
        DebugLogger.success('State updated successfully');
        
        // Fit camera to show both markers - only if map controller is ready
        if (_mapInitialized && _mapController != null && routePoints.isNotEmpty) {
          DebugLogger.map('Fitting camera bounds (map initialized: $_mapInitialized)');
          _fitMapBounds(routePoints);
        } else {
          DebugLogger.warning('Map not ready for bounds fitting. Initialized: $_mapInitialized, Controller: ${_mapController != null}');
        }
      }
    } catch (e, stackTrace) {
      print('═══════════════════════════════════════════════════════════');
      print('❌ ERROR IN _loadRoute()');
      print('═══════════════════════════════════════════════════════════');
      print('Error Type: ${e.runtimeType}');
      print('Error Message: $e');
      print('Stack Trace:');
      print(stackTrace);
      print('═══════════════════════════════════════════════════════════');
      
      DebugLogger.error('Error loading route', error: e, stackTrace: stackTrace);
      
      if (!mounted) return;
      
      setState(() {
        _routeError = 'Error loading route: ${e.toString().replaceAll('Exception: ', '')}';
        _isLoadingRoute = false;
      });
      
      // Still show markers even if route fails - with distinct styles
      // Ensure custom markers are created
      if (_pickupMarkerIcon == null || _deliveryMarkerIcon == null) {
        await _createCustomMarkers();
      }
      
      final sourceMarker = Marker(
        markerId: const MarkerId('source'),
        position: LatLng(sourceLat, sourceLng),
        infoWindow: InfoWindow(
          title: '📍 PICKUP - Restaurant',
          snippet: _order?['restaurant_name'] ?? 'Pickup Location',
        ),
        icon: _pickupMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        anchor: const Offset(0.5, 1.0),
        zIndex: 2,
      );
      
      final destinationMarker = Marker(
        markerId: const MarkerId('destination'),
        position: LatLng(destLat, destLng),
        infoWindow: InfoWindow(
          title: '🏁 DELIVERY - Destination',
          snippet: _order?['destination_address'] ?? 'Drop-off Location',
        ),
        icon: _deliveryMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        anchor: const Offset(0.5, 1.0),
        zIndex: 1,
      );
      
      final markers = {
        sourceMarker,
        destinationMarker,
      };
      
      if (mounted) {
        setState(() {
          _markers = markers;
          _isLoadingRoute = false;
        });
        
        // Try to fit camera to markers
        if (_mapInitialized && _mapController != null) {
          final positions = markers.map((m) => m.position).toList();
          _fitMapBounds(positions);
        }
      }
    }
  }

  // Helper method to fit map bounds
  void _fitMapBounds(List<LatLng> points) {
    if (points.isEmpty || _mapController == null || !mounted) {
      DebugLogger.warning('Cannot fit bounds: points=${points.length}, controller=${_mapController != null}, mounted=$mounted');
      return;
    }
    
    try {
      DebugLogger.map('Fitting map bounds for ${points.length} points');
      double minLat = points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b);
      double maxLat = points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b);
      double minLng = points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b);
      double maxLng = points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b);
      
      double latPadding = (maxLat - minLat) * 0.2;
      double lngPadding = (maxLng - minLng) * 0.2;
      
      DebugLogger.map('Bounds: SW(${minLat - latPadding}, ${minLng - lngPadding}) NE(${maxLat + latPadding}, ${maxLng + lngPadding})');
      
      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat - latPadding, minLng - lngPadding),
            northeast: LatLng(maxLat + latPadding, maxLng + lngPadding),
          ),
          100,
        ),
      );
      DebugLogger.success('Camera bounds animation started');
    } catch (e, stackTrace) {
      DebugLogger.error('Error fitting map bounds', error: e, stackTrace: stackTrace);
    }
  }

  Future<void> _acceptOrder() async {
    if (_isAccepting || _isRejecting || _isUpdatingStatus) return;
    
    setState(() => _isAccepting = true);
    
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.acceptOrder(widget.orderId);
      
      // Show success animation
      _successAnimationController.forward();
      
      if (mounted) {
        _showSuccessSnackBar('Order accepted successfully! 🎉');
        await Future.delayed(const Duration(milliseconds: 500));
        await _loadOrder();
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = e.toString().replaceAll('Exception: ', '');
        if (errorMsg.contains('detail')) {
          try {
            final detailMatch = RegExp(r'"detail":"([^"]+)"').firstMatch(errorMsg);
            if (detailMatch != null) {
              errorMsg = detailMatch.group(1)!;
            }
          } catch (_) {}
        }
        _showErrorSnackBar('Failed to accept order: $errorMsg');
      }
    } finally {
      if (mounted) {
        setState(() => _isAccepting = false);
        _successAnimationController.reset();
      }
    }
  }

  Future<void> _rejectOrder() async {
    if (_isAccepting || _isRejecting || _isUpdatingStatus) return;
    
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Reject Order?'),
        content: const Text('Are you sure you want to reject this order? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    setState(() => _isRejecting = true);
    
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.rejectOrder(widget.orderId);
      
      if (mounted) {
        _showSuccessSnackBar('Order rejected');
        await Future.delayed(const Duration(milliseconds: 300));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = e.toString().replaceAll('Exception: ', '');
        if (errorMsg.contains('detail')) {
          try {
            final detailMatch = RegExp(r'"detail":"([^"]+)"').firstMatch(errorMsg);
            if (detailMatch != null) {
              errorMsg = detailMatch.group(1)!;
            }
          } catch (_) {}
        }
        _showErrorSnackBar('Failed to reject order: $errorMsg');
      }
    } finally {
      if (mounted) {
        setState(() => _isRejecting = false);
      }
    }
  }

  Future<void> _updateStatus(String status) async {
    if (_isAccepting || _isRejecting || _isUpdatingStatus) return;
    
    setState(() {
      _isUpdatingStatus = true;
      _updatingStatusType = status;
    });
    
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.updateOrderStatus(widget.orderId, status);
      
      // Show success animation
      _successAnimationController.forward();
      
      if (mounted) {
        _showSuccessSnackBar('Status updated successfully! ✅');
        await Future.delayed(const Duration(milliseconds: 500));
        await _loadOrder();
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = e.toString().replaceAll('Exception: ', '');
        if (errorMsg.contains('detail')) {
          try {
            final detailMatch = RegExp(r'"detail":"([^"]+)"').firstMatch(errorMsg);
            if (detailMatch != null) {
              errorMsg = detailMatch.group(1)!;
            }
          } catch (_) {}
        }
        _showErrorSnackBar('Failed to update status: $errorMsg');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingStatus = false;
          _updatingStatusType = null;
        });
        _successAnimationController.reset();
      }
    }
  }

  void _showSuccessSnackBar(String message) {
        ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
            backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
          ),
        );
      }

  void _showErrorSnackBar(String message) {
        ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  List<Widget> _buildStatusButtons() {
    if (_order == null) return [];
    
    final status = _order!['status'];
    final buttons = <Widget>[];

    if (status == 'assigned') {
      buttons.addAll([
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _isAccepting ? _pulseAnimation.value : 1.0,
              child: _buildActionButton(
                onPressed: _isAccepting || _isRejecting ? null : _acceptOrder,
                icon: _isAccepting ? null : Icons.check_circle,
                label: _isAccepting ? 'Accepting...' : 'Accept Order',
                color: Colors.green,
                isLoading: _isAccepting,
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        _buildActionButton(
          onPressed: _isAccepting || _isRejecting ? null : _rejectOrder,
          icon: Icons.close,
          label: _isRejecting ? 'Rejecting...' : 'Reject',
          color: Colors.red,
          isLoading: _isRejecting,
          isOutlined: true,
        ),
      ]);
    } else if (status == 'accepted') {
      buttons.add(_buildActionButton(
        onPressed: _isUpdatingStatus ? null : () => _updateStatus('reached_restaurant'),
        icon: Icons.restaurant,
        label: _isUpdatingStatus && _updatingStatusType == 'reached_restaurant' ? 'Updating...' : 'Reached Restaurant',
        color: Colors.blue,
        isLoading: _isUpdatingStatus && _updatingStatusType == 'reached_restaurant',
      ));
    } else if (status == 'reached_restaurant') {
      buttons.add(_buildActionButton(
        onPressed: _isUpdatingStatus ? null : () => _updateStatus('picked_food'),
        icon: Icons.shopping_bag,
        label: _isUpdatingStatus && _updatingStatusType == 'picked_food' ? 'Updating...' : 'Picked Food',
        color: Colors.orange,
        isLoading: _isUpdatingStatus && _updatingStatusType == 'picked_food',
      ));
    } else if (status == 'picked_food') {
      buttons.add(_buildActionButton(
        onPressed: _isUpdatingStatus ? null : () => _updateStatus('out_for_delivery'),
        icon: Icons.delivery_dining,
        label: _isUpdatingStatus && _updatingStatusType == 'out_for_delivery' ? 'Updating...' : 'Out for Delivery',
        color: Colors.purple,
        isLoading: _isUpdatingStatus && _updatingStatusType == 'out_for_delivery',
      ));
    } else if (status == 'out_for_delivery') {
      buttons.add(_buildActionButton(
        onPressed: _isUpdatingStatus ? null : () => _updateStatus('reached_destination'),
        icon: Icons.location_on,
        label: _isUpdatingStatus && _updatingStatusType == 'reached_destination' ? 'Updating...' : 'Reached Destination',
        color: Colors.teal,
        isLoading: _isUpdatingStatus && _updatingStatusType == 'reached_destination',
      ));
    } else if (status == 'reached_destination') {
      buttons.add(_buildActionButton(
        onPressed: _isUpdatingStatus ? null : () => _updateStatus('delivered'),
        icon: Icons.check_circle,
        label: _isUpdatingStatus && _updatingStatusType == 'delivered' ? 'Completing...' : 'Mark as Delivered',
        color: Colors.green,
        isLoading: _isUpdatingStatus && _updatingStatusType == 'delivered',
      ));
    }

    return buttons;
  }

  Widget _buildActionButton({
    required VoidCallback? onPressed,
    required IconData? icon,
    required String label,
    required Color color,
    bool isLoading = false,
    bool isOutlined = false,
  }) {
    final button = isOutlined
        ? OutlinedButton.icon(
            onPressed: onPressed,
            icon: isLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  )
                : Icon(icon, size: 20),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color, width: 2),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        : ElevatedButton.icon(
            onPressed: onPressed,
            icon: isLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Icon(icon, size: 20),
            label: Text(label),
          style: ElevatedButton.styleFrom(
              backgroundColor: color,
            foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: isLoading ? 0.98 : 1.0,
          child: Opacity(
            opacity: onPressed == null ? 0.6 : 1.0,
            child: button,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    DebugLogger.separator(label: 'OrderDetail Build');
    DebugLogger.state('Loading: $_isLoading, Map initialized: $_mapInitialized, Markers: ${_markers.length}, Polylines: ${_polylines.length}, Route points: ${_routePoints.length}');
    
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Order Details'),
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Loading order details...',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_order == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Order Details'),
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'Order not found',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.arrow_back),
                label: const Text('Go Back'),
              ),
            ],
          ),
        ),
      );
    }

    final order = _order!;
    // Parse coordinates - they might be strings or doubles
    double? sourceLat;
    double? sourceLng;
    double? destLat;
    double? destLng;
    
    // Parse source latitude
    if (order['source_latitude'] != null) {
      if (order['source_latitude'] is String) {
        sourceLat = double.tryParse(order['source_latitude']);
      } else if (order['source_latitude'] is num) {
        sourceLat = (order['source_latitude'] as num).toDouble();
      }
    }
    
    // Parse source longitude
    if (order['source_longitude'] != null) {
      if (order['source_longitude'] is String) {
        sourceLng = double.tryParse(order['source_longitude']);
      } else if (order['source_longitude'] is num) {
        sourceLng = (order['source_longitude'] as num).toDouble();
      }
    }
    
    // Parse destination latitude
    if (order['destination_latitude'] != null) {
      if (order['destination_latitude'] is String) {
        destLat = double.tryParse(order['destination_latitude']);
      } else if (order['destination_latitude'] is num) {
        destLat = (order['destination_latitude'] as num).toDouble();
      }
    }
    
    // Parse destination longitude
    if (order['destination_longitude'] != null) {
      if (order['destination_longitude'] is String) {
        destLng = double.tryParse(order['destination_longitude']);
      } else if (order['destination_longitude'] is num) {
        destLng = (order['destination_longitude'] as num).toDouble();
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Details'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadOrder,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadOrder,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Builder(
          builder: (context) {
            final statusButtons = _buildStatusButtons();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                  // Action Buttons at Top - Beautiful UI/UX
                  if (statusButtons.isNotEmpty)
                    Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.primaryContainer,
                        Theme.of(context).colorScheme.primaryContainer.withOpacity(0.7),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.touch_app,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Quick Actions',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: statusButtons,
                      ),
                    ],
                  ),
                ),
              
              // Order Status Progress
              OrderStatusProgress(
                currentStatus: order['status'],
                statusTimestamps: order['status_timestamps'],
              ),
              
              const SizedBox(height: 8),
              
              // Map with Route
              // Map Legend
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Source/Pickup Legend
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade300, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: Colors.orange,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'PICKUP',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Destination/Delivery Legend
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade300, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'DELIVERY',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Map Container
              Container(
                height: 350,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      (sourceLat != null && sourceLng != null && destLat != null && destLng != null)
                          ? Builder(
                              builder: (context) {
                                DebugLogger.map('Building map widget - Loading route: $_isLoadingRoute, Markers: ${_markers.length}');
                                
                                // Show loading if route is loading and no markers yet
                                if (_isLoadingRoute && _markers.isEmpty) {
                                  DebugLogger.map('Showing loading indicator');
                                  return Container(
                                    color: Colors.grey[100],
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                
                                // Show map widget - ensure we have at least basic markers
                                try {
                                  DebugLogger.separator(label: 'Creating GoogleMap Widget');
                                  DebugLogger.info('Platform: ${kIsWeb ? "Web" : "Mobile"}');
                                  DebugLogger.info('Coordinates - Source: ($sourceLat, $sourceLng), Dest: ($destLat, $destLng)');
                                  
                                  // Create basic markers if we don't have any yet
                                  Set<Marker> displayMarkers = _markers;
                                  if (displayMarkers.isEmpty && sourceLat != null && sourceLng != null && destLat != null && destLng != null) {
                                    DebugLogger.map('Creating fallback markers');
                                    // Ensure custom markers are created (use fallback if not ready)
                                    if (_pickupMarkerIcon == null || _deliveryMarkerIcon == null) {
                                      // Create markers asynchronously but use fallback for now
                                      _createCustomMarkers().catchError((e) {
                                        DebugLogger.error('Failed to create custom markers', error: e);
                                      });
                                    }
                                    
                                    displayMarkers = {
                        Marker(
                          markerId: const MarkerId('source'),
                                        position: LatLng(sourceLat!, sourceLng!),
                                        infoWindow: const InfoWindow(
                                          title: '📍 PICKUP',
                                          snippet: 'Source Location',
                                        ),
                                        icon: _pickupMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                                        anchor: const Offset(0.5, 1.0),
                                        zIndex: 2,
                        ),
                        Marker(
                          markerId: const MarkerId('destination'),
                                        position: LatLng(destLat!, destLng!),
                                        infoWindow: const InfoWindow(
                                          title: '🏁 DELIVERY',
                                          snippet: 'Destination Location',
                                        ),
                                        icon: _deliveryMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                                        anchor: const Offset(0.5, 1.0),
                                        zIndex: 1,
                                      ),
                                    };
                                  }
                                  
                                  DebugLogger.map('Rendering GoogleMap with ${displayMarkers.length} markers, ${_polylines.length} polylines');
                                  
                                  return Stack(
                                    children: [
                                      GoogleMap(
                                        key: ValueKey('map_${sourceLat}_${sourceLng}_${destLat}_${destLng}'),
                                        initialCameraPosition: CameraPosition(
                                          target: LatLng(sourceLat!, sourceLng!),
                                          zoom: 12,
                                        ),
                                        markers: displayMarkers,
                                        polylines: _polylines,
                                        mapType: MapType.normal,
                                        myLocationButtonEnabled: false,
                                        zoomControlsEnabled: true,
                                        compassEnabled: true,
                                        mapToolbarEnabled: false,
                                        onMapCreated: (GoogleMapController controller) {
                                      try {
                                        DebugLogger.separator(label: 'GoogleMap onMapCreated');
                                        DebugLogger.success('GoogleMap controller received');
                        _mapController = controller;
                                        _mapInitialized = true;
                                        DebugLogger.success('Map controller initialized and ready');
                                        DebugLogger.map('Current markers: ${_markers.length}, Route points: ${_routePoints.length}');
                                        
                                        // Wait a bit for map to fully render, then fit bounds
                                        Future.delayed(const Duration(milliseconds: 800), () {
                                          if (mounted && _mapController != null) {
                                            DebugLogger.map('Delayed callback: attempting to fit bounds');
                                            if (_routePoints.isNotEmpty) {
                                              DebugLogger.map('Fitting to route points');
                                              _fitMapBounds(_routePoints);
                                            } else if (_markers.isNotEmpty) {
                                              DebugLogger.map('Fitting to markers');
                                              final positions = _markers.map((m) => m.position).toList();
                                              _fitMapBounds(positions);
                                            } else {
                                              DebugLogger.warning('No route points or markers to fit bounds');
                                            }
                                          } else {
                                            DebugLogger.warning('Map not mounted or controller null in delayed callback');
                                          }
                                        });
                                      } catch (e, stackTrace) {
                                        DebugLogger.error('Error in onMapCreated callback', error: e, stackTrace: stackTrace);
                                        if (mounted) {
                                          setState(() {
                                            _mapInitialized = false;
                                          });
                                        }
                                      }
                                    },
                                    onCameraMoveStarted: () {
                                      DebugLogger.map('Camera move started');
                                    },
                                    onCameraIdle: () {
                                      DebugLogger.map('Camera idle');
                                    },
                                      ),
                                      // Error message overlay
                                      if (_routeError != null)
                                        Positioned(
                                          bottom: 10,
                                          left: 10,
                                          right: 10,
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: Colors.red[50],
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: Colors.red, width: 1),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(Icons.warning, color: Colors.red, size: 20),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _routeError!,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.red[900],
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      // Debug info overlay (only in debug mode)
                                      if (kDebugMode && _routePoints.isNotEmpty)
                                        Positioned(
                                          top: 10,
                                          left: 10,
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: Colors.black87,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Debug Info:',
                                                  style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold, fontSize: 10),
                                                ),
                                                Text('Route Points: ${_routePoints.length}', style: TextStyle(color: Colors.white, fontSize: 10)),
                                                Text('Markers: ${_markers.length}', style: TextStyle(color: Colors.white, fontSize: 10)),
                                                Text('Polylines: ${_polylines.length}', style: TextStyle(color: Colors.white, fontSize: 10)),
                                                if (_routePoints.length >= 2) ...[
                                                  Text('First: ${_routePoints.first.latitude.toStringAsFixed(4)}, ${_routePoints.first.longitude.toStringAsFixed(4)}', 
                                                    style: TextStyle(color: Colors.white, fontSize: 9)),
                                                  Text('Last: ${_routePoints.last.latitude.toStringAsFixed(4)}, ${_routePoints.last.longitude.toStringAsFixed(4)}', 
                                                    style: TextStyle(color: Colors.white, fontSize: 9)),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                } catch (e, stackTrace) {
                                  DebugLogger.error('Error creating GoogleMap widget', error: e, stackTrace: stackTrace);
                                  return Container(
                                    color: Colors.red[50],
                                    child: Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.error_outline, size: 48, color: Colors.red[400]),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Map failed to load',
                                            style: TextStyle(color: Colors.red[600]),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Error: ${e.toString()}',
                                            style: TextStyle(color: Colors.red[400], fontSize: 12),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }
                      },
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                                    Icon(Icons.map_outlined, size: 48, color: Colors.grey[400]),
                            const SizedBox(height: 8),
                            Text(
                                      sourceLat == null || sourceLng == null || destLat == null || destLng == null
                                          ? 'Location data not available'
                                          : 'Loading map...',
                                      style: TextStyle(color: Colors.grey[600]),
                                    ),
                                    if (_isLoadingRoute)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 16),
                                        child: CircularProgressIndicator(),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                      // Route info overlay
                      if (_routeInfo != null && !_isLoadingRoute)
                        Positioned(
                          top: 10,
                          left: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.directions, size: 16, color: Colors.blue[700]),
                                const SizedBox(width: 8),
                                Text(
                                  '${_routeInfo!['distance']} • ${_routeInfo!['duration']}',
                              style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                      // Loading indicator
                      if (_isLoadingRoute)
                        const Positioned.fill(
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 8),
              
              // Order Details Card
              Card(
                margin: const EdgeInsets.all(16),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                      // Restaurant Name
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.restaurant,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                    order['restaurant_name'] ?? 'Unknown Restaurant',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Details
                  _buildDetailRow(
                    Icons.location_on,
                    'From',
                    order['source_address'],
                        Colors.red,
                  ),
                      const SizedBox(height: 16),
                  _buildDetailRow(
                    Icons.location_on,
                    'To',
                    order['destination_address'],
                        Colors.green,
                  ),
                      const SizedBox(height: 16),
                  _buildDetailRow(
                    Icons.attach_money,
                    'Earnings',
                        '\$${order['earnings']?.toStringAsFixed(2) ?? '0.00'}',
                        Colors.green,
                  ),
                      const SizedBox(height: 16),
                  _buildDetailRow(
                    Icons.receipt,
                    'Order Price',
                        '\$${order['price']?.toStringAsFixed(2) ?? '0.00'}',
                        Colors.blue,
                  ),
                  if (order['customer_name'] != null) ...[
                        const SizedBox(height: 16),
                    _buildDetailRow(
                      Icons.person,
                      'Customer',
                      order['customer_name'],
                          Colors.purple,
                    ),
                  ],
                  if (order['customer_phone'] != null) ...[
                        const SizedBox(height: 16),
                    _buildPhoneRow(
                      order['customer_phone'],
                    ),
                      ],
                      if (order['notes'] != null && order['notes'].toString().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.note, size: 20, color: Colors.grey[700]),
                                  const SizedBox(width: 8),
                                  Text(
                      'Notes',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[700],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                      order['notes'],
                                style: const TextStyle(
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    )
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, Color iconColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhoneRow(String phoneNumber) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.green.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.phone,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer Phone',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  phoneNumber,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: () => _makePhoneCall(phoneNumber),
            icon: const Icon(Icons.call, size: 20),
            label: const Text('Call'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 2,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    try {
      // Remove any non-digit characters except + for international numbers
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
      final phoneUri = Uri.parse('tel:$cleanNumber');
      
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cannot make phone call to $phoneNumber'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error making phone call: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'assigned':
        return Icons.assignment;
      case 'accepted':
        return Icons.check_circle;
      case 'reached_restaurant':
        return Icons.restaurant;
      case 'picked_food':
        return Icons.shopping_bag;
      case 'out_for_delivery':
        return Icons.delivery_dining;
      case 'reached_destination':
        return Icons.location_on;
      case 'delivered':
        return Icons.check_circle_outline;
      default:
        return Icons.info;
    }
  }

  String _formatStatus(String status) {
    return status.split('_').map((word) {
      return word[0].toUpperCase() + word.substring(1);
    }).join(' ');
  }
}
