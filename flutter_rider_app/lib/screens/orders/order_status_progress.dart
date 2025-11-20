import 'package:flutter/material.dart';

class OrderStatusProgress extends StatelessWidget {
  final String currentStatus;
  final Map<String, dynamic>? statusTimestamps;

  const OrderStatusProgress({
    super.key,
    required this.currentStatus,
    this.statusTimestamps,
  });

  // Define all order statuses in sequence
  static const List<Map<String, dynamic>> statuses = [
    {
      'status': 'assigned',
      'label': 'Assigned',
      'icon': Icons.assignment,
      'color': Colors.blue,
    },
    {
      'status': 'accepted',
      'label': 'Accepted',
      'icon': Icons.check_circle,
      'color': Colors.green,
    },
    {
      'status': 'reached_restaurant',
      'label': 'Reached Restaurant',
      'icon': Icons.restaurant,
      'color': Colors.orange,
    },
    {
      'status': 'picked_food',
      'label': 'Picked Food',
      'icon': Icons.shopping_bag,
      'color': Colors.purple,
    },
    {
      'status': 'out_for_delivery',
      'label': 'Out for Delivery',
      'icon': Icons.delivery_dining,
      'color': Colors.teal,
    },
    {
      'status': 'reached_destination',
      'label': 'Reached Destination',
      'icon': Icons.location_on,
      'color': Colors.indigo,
    },
    {
      'status': 'delivered',
      'label': 'Delivered',
      'icon': Icons.check_circle_outline,
      'color': Colors.green,
    },
  ];

  int _getCurrentStatusIndex() {
    return statuses.indexWhere((s) => s['status'] == currentStatus);
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _getCurrentStatusIndex();
    final isCompleted = currentIndex >= 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            Colors.grey[50]!,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.timeline,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Order Progress',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ...statuses.asMap().entries.map((entry) {
            final index = entry.key;
            final status = entry.value;
            final isCompleted = currentIndex >= index;
            final isCurrent = currentIndex == index;
            final isPending = currentIndex < index;

            return _buildStatusItem(
              status: status,
              index: index,
              isCompleted: isCompleted,
              isCurrent: isCurrent,
              isPending: isPending,
              isLast: index == statuses.length - 1,
              timestamp: statusTimestamps?[status['status']],
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildStatusItem({
    required Map<String, dynamic> status,
    required int index,
    required bool isCompleted,
    required bool isCurrent,
    required bool isPending,
    required bool isLast,
    String? timestamp,
  }) {
    final statusColor = status['color'] as Color;
    final icon = status['icon'] as IconData;
    final label = status['label'] as String;

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Icon with animation
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCompleted
                    ? statusColor
                    : isCurrent
                        ? statusColor.withOpacity(0.2)
                        : Colors.grey[200],
                border: Border.all(
                  color: isCurrent
                      ? statusColor
                      : isCompleted
                          ? statusColor
                          : Colors.grey[300]!,
                  width: isCurrent ? 3 : 2,
                ),
                boxShadow: isCurrent
                    ? [
                        BoxShadow(
                          color: statusColor.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: isCompleted
                    ? Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 24,
                      )
                    : isCurrent
                        ? Icon(
                            icon,
                            color: statusColor,
                            size: 24,
                          )
                        : Icon(
                            icon,
                            color: Colors.grey[400],
                            size: 20,
                          ),
              ),
            ),
            const SizedBox(width: 16),
            // Status Label and Arrow
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: isCurrent
                                ? FontWeight.bold
                                : isCompleted
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                            color: isCompleted
                                ? statusColor
                                : isCurrent
                                    ? statusColor
                                    : Colors.grey[600],
                          ),
                        ),
                      ),
                      if (isCompleted && !isLast)
                        Icon(
                          Icons.arrow_forward,
                          color: statusColor,
                          size: 20,
                        ),
                      if (isCurrent && !isLast)
                        Icon(
                          Icons.arrow_forward,
                          color: statusColor.withOpacity(0.5),
                          size: 20,
                        ),
                    ],
                  ),
                  if (isPending && !isLast)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Pending',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  if (isCurrent)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Current Step',
                          style: TextStyle(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (timestamp != null && (isCompleted || isCurrent))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _formatTimestamp(timestamp),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        // Connector Line with animation
        if (!isLast)
          Padding(
            padding: const EdgeInsets.only(left: 24, top: 8, bottom: 8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              width: 3,
              height: 30,
              decoration: BoxDecoration(
                gradient: isCompleted
                    ? LinearGradient(
                        colors: [
                          statusColor,
                          statuses[index + 1]['color'] as Color,
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    : null,
                color: isCompleted ? null : Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
                boxShadow: isCompleted
                    ? [
                        BoxShadow(
                          color: statusColor.withOpacity(0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
            ),
          ),
      ],
    );
  }

  String _formatTimestamp(String timestamp) {
    try {
      // Parse ISO timestamp
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inDays > 0) {
        return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return timestamp;
    }
  }
}

