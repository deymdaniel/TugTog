import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'main_navigation_screen.dart';

class OrderStatusScreen extends StatefulWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  late final Stream<List<Map<String, dynamic>>> _orderStream;

  @override
  void initState() {
    super.initState();
    // Realtime streaming of order details
    _orderStream = SupabaseService.instance.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', widget.orderId);
  }

  Widget _buildStepIndicator(String currentStatus, bool isDark) {
    // Escrow steps list: pending_payment -> paid_escrow -> shipped -> delivered -> completed
    final steps = [
      {'status': 'pending_payment', 'label': 'Checkout', 'icon': LucideIcons.shoppingBag},
      {'status': 'paid_escrow', 'label': 'Escrow Lock', 'icon': LucideIcons.shieldCheck},
      {'status': 'shipped', 'label': 'Shipped', 'icon': LucideIcons.truck},
      {'status': 'delivered', 'label': 'Delivered', 'icon': LucideIcons.packageCheck},
      {'status': 'completed', 'label': 'Completed', 'icon': LucideIcons.checkCircle2},
    ];

    int currentIndex = steps.indexWhere((s) => s['status'] == currentStatus);
    if (currentIndex == -1) {
      if (currentStatus == 'disputed') currentIndex = 3; // Position at dispute
      if (currentStatus == 'refunded') currentIndex = 4; // Position at refunded
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(steps.length, (index) {
          final step = steps[index];
          final isCompleted = currentIndex >= index;
          final isActive = step['status'] == currentStatus;

          Color indicatorColor;
          if (isActive) {
            indicatorColor = isDark ? AppColors.darkPrimary : AppColors.primary;
          } else if (isCompleted) {
            indicatorColor = const Color(0xFF10B981);
          } else {
            indicatorColor = isDark ? Colors.white24 : Colors.black12;
          }

          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == 0
                            ? Colors.transparent
                            : (currentIndex >= index
                                ? const Color(0xFF10B981)
                                : (isDark ? Colors.white12 : Colors.black12)),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isActive
                            ? indicatorColor.withOpacity(0.12)
                            : (isCompleted ? const Color(0xFF10B981).withOpacity(0.1) : Colors.transparent),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: indicatorColor,
                          width: isActive ? 2 : 1.5,
                        ),
                      ),
                      child: Icon(
                        step['icon'] as IconData,
                        size: 14,
                        color: indicatorColor,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == steps.length - 1
                            ? Colors.transparent
                            : (currentIndex > index
                                ? const Color(0xFF10B981)
                                : (isDark ? Colors.white12 : Colors.black12)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  step['label'] as String,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: isActive || isCompleted ? FontWeight.bold : FontWeight.normal,
                    color: isActive
                        ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                        : (isCompleted
                            ? const Color(0xFF10B981)
                            : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary)),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStatusContent(String status, Map<String, dynamic> order, bool isDark, BuildContext context) {
    final double price = (order['total_price_cents'] as int) / 100;
    
    switch (status) {
      case 'pending_payment':
        return Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            const Text(
              'Awaiting Escrow Deposit',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Please complete the payment in the browser window. We will lock this item once the transaction completes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                // Navigate back home to check feed
                Navigator.pushAndRemoveUntil(
                  context,
                  kIsWeb || !Platform.isIOS
                      ? MaterialPageRoute(builder: (context) => const MainNavigationScreen())
                      : CupertinoPageRoute(builder: (context) => const MainNavigationScreen()),
                  (route) => false,
                );
              },
              child: const Text('RETURN TO DISCOVER'),
            ),
          ],
        );
      case 'paid_escrow':
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.shieldCheck, size: 48, color: Color(0xFF10B981)),
            ),
            const SizedBox(height: 24),
            const Text(
              'Escrow Locked & Secured',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '₱${price.toStringAsFixed(2)} is locked in escrow. The seller has been notified to dispatch the item.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  kIsWeb || !Platform.isIOS
                      ? MaterialPageRoute(builder: (context) => const MainNavigationScreen())
                      : CupertinoPageRoute(builder: (context) => const MainNavigationScreen()),
                  (route) => false,
                );
              },
              child: const Text('DISMISS'),
            ),
          ],
        );
      case 'shipped':
        return Column(
          children: [
            const Icon(LucideIcons.truck, size: 48, color: Colors.blue),
            const SizedBox(height: 24),
            const Text(
              'Item is Dispatched!',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Courier: ${order['courier_name'] ?? 'J&T Express'}\nTracking No: ${order['tracking_number'] ?? 'Pending'}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'delivered':
        return Column(
          children: [
            const Icon(LucideIcons.packageCheck, size: 48, color: Colors.indigo),
            const SizedBox(height: 24),
            const Text(
              'Package Delivered',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'The 48-hour review period has begun. Please inspect your item and confirm completion or raise a dispute if it skips.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'completed':
        return Column(
          children: [
            const Icon(LucideIcons.checkCircle2, size: 48, color: Color(0xFF10B981)),
            const SizedBox(height: 24),
            const Text(
              'Transaction Completed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Escrow funds released to the seller. Thank you for using TugTog!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'disputed':
        return Column(
          children: [
            const Icon(LucideIcons.shieldAlert, size: 48, color: Colors.red),
            const SizedBox(height: 24),
            const Text(
              'Order Disputed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Funds are held in escrow pending mediation. Please check dispute logs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'refunded':
        return Column(
          children: [
            const Icon(LucideIcons.refreshCw, size: 48, color: Colors.orange),
            const SizedBox(height: 24),
            const Text(
              'Order Refunded',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Funds have been returned to your original payment method.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TRANSACTION STATUS'),
        automaticallyImplyLeading: false, // Prevent going back while paying
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _orderStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text('Failed to load order: ${snapshot.error}'),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('Order not found.'));
          }

          final order = snapshot.data!.first;
          final status = order['status'] as String;

          return Column(
            children: [
              // Stepper indicator header
              _buildStepIndicator(status, isDark),
              const Divider(),

              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Core status content
                        _buildStatusContent(status, order, isDark, context),
                        const SizedBox(height: 40),

                        // Order Detail Summary card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ORDER DETAILS',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Order ID'),
                                    Expanded(
                                      child: Text(
                                        order['id'],
                                        textAlign: TextAlign.end,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Date Created'),
                                    Text(
                                      DateTime.parse(order['created_at'])
                                          .toLocal()
                                          .toString()
                                          .substring(0, 16),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Total Locked'),
                                    Text(
                                      '₱${((order['total_price_cents'] as int) / 100).toStringAsFixed(2)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
