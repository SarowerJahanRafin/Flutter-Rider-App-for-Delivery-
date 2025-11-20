import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import 'order_detail_screen.dart';
import 'order_card.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<dynamic> _orders = [];
  bool _isLoading = true;
  String _selectedFilter = 'all';
  Timer? _pollingTimer;
  Set<String> _previousOrderIds = {};

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
    _loadOrders();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    await NotificationService().initialize();
  }

  void _startPolling() {
    // Poll for new orders every 10 seconds
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _checkForNewOrders();
    });
  }

  Future<void> _checkForNewOrders() async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      
      if (authService.user == null) return;
      
      final newOrders = await apiService.getOrders(riderId: authService.user!['id']);
      
      // Check for newly assigned orders
      final currentOrderIds = newOrders
          .where((order) => order['status'] == 'assigned' && order['rider_id'] == authService.user!['id'])
          .map((order) => order['id'] as String)
          .toSet();
      
      final newlyAssigned = currentOrderIds.difference(_previousOrderIds);
      
      for (final orderId in newlyAssigned) {
        final order = newOrders.firstWhere((o) => o['id'] == orderId);
        await NotificationService().showOrderAssignedNotification(
          orderId: orderId,
          restaurantName: order['restaurant_name'] ?? 'Restaurant',
          destination: order['destination_address'] ?? 'Destination',
        );
      }
      
      // Check for cancelled orders (orders that were assigned but are no longer assigned or status changed to cancelled)
      final previousAssignedIds = _previousOrderIds;
      final cancelledOrders = previousAssignedIds.difference(currentOrderIds);
      
      // Also check for orders that changed status to cancelled
      final cancelledStatusOrders = newOrders
          .where((order) => 
              (order['status'] == 'cancelled' || order['status'] == 'canceled') &&
              previousAssignedIds.contains(order['id'] as String))
          .toList();
      
      for (final order in cancelledStatusOrders) {
        await NotificationService().showOrderCancelledNotification(
          orderId: order['id'] as String,
          restaurantName: order['restaurant_name'] ?? 'Restaurant',
        );
      }
      
      for (final orderId in cancelledOrders) {
        // Only notify if it's not already in cancelled status orders
        if (!cancelledStatusOrders.any((o) => o['id'] == orderId)) {
          final order = _orders.firstWhere(
            (o) => o['id'] == orderId,
            orElse: () => {'restaurant_name': 'Restaurant'},
          );
          await NotificationService().showOrderCancelledNotification(
            orderId: orderId,
            restaurantName: order['restaurant_name'] ?? 'Restaurant',
          );
        }
      }
      
      if (mounted) {
        setState(() {
          _previousOrderIds = currentOrderIds;
        });
        _loadOrders(); // Refresh the list
      }
    } catch (e) {
      // Silently fail polling
      debugPrint('Polling error: $e');
    }
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      
      String? status;
      if (_selectedFilter == 'assigned') {
        status = 'assigned';
      } else if (_selectedFilter == 'active') {
        // Get active orders (accepted, reached_restaurant, etc.)
        _orders = await apiService.getOrders(riderId: authService.user!['id']);
        _orders = _orders.where((order) => 
          order['status'] != 'delivered' && 
          order['status'] != 'rejected' &&
          order['status'] != 'pending'
        ).toList();
        setState(() => _isLoading = false);
        return;
      }
      
      if (_selectedFilter == 'assigned') {
        _orders = await apiService.getOrders(status: status);
        _orders = _orders.where((order) => 
          order['rider_id'] == authService.user!['id']
        ).toList();
      } else {
        _orders = await apiService.getOrders(riderId: authService.user!['id']);
      }
      
      // Update previous order IDs for notification tracking
      if (mounted) {
        setState(() {
          _previousOrderIds = _orders
              .where((order) => order['status'] == 'assigned' && order['rider_id'] == authService.user!['id'])
              .map((order) => order['id'] as String)
              .toSet();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading orders: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('All')),
                    ButtonSegment(value: 'assigned', label: Text('Assigned')),
                    ButtonSegment(value: 'active', label: Text('Active')),
                  ],
                  selected: {_selectedFilter},
                  onSelectionChanged: (Set<String> newSelection) {
                    setState(() {
                      _selectedFilter = newSelection.first;
                      _loadOrders();
                    });
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadOrders,
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _orders.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inbox_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No orders available',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadOrders,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _orders.length,
                        itemBuilder: (context, index) {
                          return OrderCard(
                            order: _orders[index],
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => OrderDetailScreen(
                                    orderId: _orders[index]['id'],
                                  ),
                                ),
                              ).then((_) => _loadOrders());
                            },
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

