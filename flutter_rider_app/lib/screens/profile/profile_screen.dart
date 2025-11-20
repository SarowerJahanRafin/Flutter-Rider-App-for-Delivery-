import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../auth/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? statistics;
  bool isLoadingStats = false;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadStatistics();
  }

  Future<void> _loadUserData() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    // If user data is not loaded, fetch it
    if (authService.user == null) {
      try {
        await authService.checkAuth();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load user data: $e')),
          );
        }
      }
    }
  }

  Future<void> _loadStatistics() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final user = authService.user;
    
    // Load statistics for both riders and admins
    if (user == null || (user['role'] != 'rider' && user['role'] != 'admin')) {
      setState(() => isLoadingStats = false);
      return;
    }
    
    setState(() => isLoadingStats = true);
    try {
      await _apiService.loadToken();
      final stats = await _apiService.getRiderStatistics();
      setState(() {
        statistics = stats;
        isLoadingStats = false;
      });
    } catch (e) {
      setState(() => isLoadingStats = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load statistics: $e')),
        );
      }
    }
  }

  String _formatCurrency(double amount) {
    return '\$${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final user = authService.user;

    if (user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            const Text('Loading user data...'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                await _loadUserData();
                setState(() {}); // Refresh UI
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    // Check if user is a rider or admin to show statistics
    final canViewStats = user['role'] == 'rider' || user['role'] == 'admin';
    
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadUserData();
          if (canViewStats) {
            await _loadStatistics();
          }
          setState(() {}); // Refresh UI
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Profile Header Card with Refresh Button
            Row(
              children: [
                Expanded(
                  child: Container(), // Spacer
                ),
                IconButton(
                  icon: isLoadingStats
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  onPressed: isLoadingStats
                      ? null
                      : () async {
                          await _loadUserData();
                          if (canViewStats) {
                            await _loadStatistics();
                          }
                          setState(() {});
                        },
                  tooltip: 'Refresh Earnings',
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Profile Header Card
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primary.withOpacity(0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white,
                    child: Text(
                      (user['full_name'] ?? user['email'] ?? 'U')
                          .substring(0, 1)
                          .toUpperCase(),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user['full_name'] ?? 'User',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    user['email'] ?? '',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Statistics Section - Show for riders and admins
          if (canViewStats) ...[
            // Total Earnings Card
            if (statistics != null)
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      Colors.green.shade400,
                      Colors.green.shade600,
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Earnings',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formatCurrency((statistics!['total_earnings'] ?? 0.0).toDouble()),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Statistics Grid
          if (statistics != null) ...[
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.3,
              children: [
                _buildStatCard(
                  context,
                  'Orders Assigned',
                  '${statistics!['total_orders_assigned'] ?? 0}',
                  Icons.assignment,
                  Colors.blue,
                ),
                _buildStatCard(
                  context,
                  'Orders Accepted',
                  '${statistics!['total_orders_accepted'] ?? 0}',
                  Icons.check_circle,
                  Colors.orange,
                ),
                _buildStatCard(
                  context,
                  'Orders Delivered',
                  '${statistics!['total_orders_delivered'] ?? 0}',
                  Icons.local_shipping,
                  Colors.purple,
                ),
                _buildStatCard(
                  context,
                  'This Month',
                  '${statistics!['orders_delivered_this_month'] ?? 0}',
                  Icons.calendar_today,
                  Colors.teal,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Monthly & Yearly Earnings
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Earnings Breakdown',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildEarningRow(
                      context,
                      'This Month',
                      _formatCurrency((statistics!['earnings_this_month'] ?? 0.0).toDouble()),
                      Icons.calendar_month,
                      Colors.blue,
                    ),
                    const Divider(height: 32),
                    _buildEarningRow(
                      context,
                      'This Year',
                      _formatCurrency((statistics!['earnings_this_year'] ?? 0.0).toDouble()),
                      Icons.date_range,
                      Colors.green,
                    ),
                  ],
                ),
              ),
            ),
          ] else if (isLoadingStats)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          ],

          const SizedBox(height: 16),

          // User Details Card
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.person, color: Theme.of(context).colorScheme.primary),
                  title: const Text('Full Name'),
                  subtitle: Text(user['full_name'] ?? 'Not provided'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.email, color: Theme.of(context).colorScheme.primary),
                  title: const Text('Email'),
                  subtitle: Text(user['email'] ?? ''),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info, color: Theme.of(context).colorScheme.primary),
                  title: const Text('User ID'),
                  subtitle: Text(
                    user['id'] ?? '',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              await authService.logout();
              if (context.mounted) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: color.withOpacity(0.1),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEarningRow(
    BuildContext context,
    String label,
    String amount,
    IconData icon,
    Color color,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                amount,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
