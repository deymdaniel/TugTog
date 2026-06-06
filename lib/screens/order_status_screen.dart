import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tugtog/widgets/dispute_bottom_sheet.dart';
import 'package:tugtog/widgets/order_status/order_summary_panel.dart';
import 'main_navigation_screen.dart';

class OrderStatusScreen extends StatefulWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  late final Stream<List<Map<String, dynamic>>> _orderStream;
  bool _isDispatching = false;
  bool _isCompleting = false;
  bool _isCancelling = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Realtime streaming of order details
    _orderStream = SupabaseService.instance.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', widget.orderId);
        
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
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

  Future<void> _confirmOrderReceived(BuildContext context, String orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Receipt'),
        content: const Text(
          'Are you sure you want to mark this order as received?\n\n'
          'This will release the escrow funds to the seller and finalize the transaction. '
          'You will not be able to file a dispute afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (!mounted) return;
      setState(() => _isCompleting = true);
      try {
        await SupabaseService.instance.client.rpc(
          'rpc_release_escrow_to_seller',
          params: {'p_order_id': orderId},
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Order marked as received! Funds released.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error releasing escrow: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isCompleting = false);
      }
    }
  }

  Widget _buildStatusContent(String status, Map<String, dynamic> order, bool isDark, BuildContext context) {
    final double price = (order['total_price_cents'] as int) / 100;
    final isBuyer = order['buyer_id'] == SupabaseService.instance.client.auth.currentUser?.id;
    final isSeller = order['seller_id'] == SupabaseService.instance.client.auth.currentUser?.id;
    
    switch (status) {
      case 'pending_payment':
        final createdAt = DateTime.parse(order['created_at']).toLocal();
        final expiresAt = createdAt.add(const Duration(minutes: 10));
        final remaining = expiresAt.difference(DateTime.now());
        
        final isExpired = remaining.isNegative;
        final mins = remaining.inMinutes.clamp(0, 10).toString().padLeft(2, '0');
        final secs = (remaining.inSeconds % 60).clamp(0, 59).toString().padLeft(2, '0');
        final checkoutUrl = order['checkout_url'] as String?;

        return Column(
          children: [
            // Glassmorphic Countdown Timer
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                  decoration: BoxDecoration(
                    color: isExpired 
                        ? Colors.red.withValues(alpha: 0.1) 
                        : (isDark ? Colors.black.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isExpired ? Colors.red.withValues(alpha: 0.5) : Colors.white24,
                      width: 0.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isExpired ? 'TIME EXPIRED' : 'TIME REMAINING',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: isExpired ? Colors.red : (isDark ? AppColors.darkPrimary : AppColors.primary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$mins:$secs',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          color: isExpired ? Colors.red : (isDark ? AppColors.darkForeground : AppColors.foreground),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Awaiting Escrow Deposit',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              isSeller
                  ? 'The buyer is currently completing the payment. Please wait.'
                  : (isExpired
                      ? 'Your lock on this item has expired. The order will be cancelled shortly.'
                      : 'Please complete the payment. If you accidentally closed the browser, you can resume below.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            if (isBuyer && !isExpired && checkoutUrl != null)
              SizedBox(
                width: double.infinity,
                child: BouncingButton(
                  onPressed: () async {
                    final uri = Uri.parse(checkoutUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  borderRadius: 16,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.creditCard, size: 20, color: Colors.white),
                      SizedBox(width: 8),
                      Text('RESUME PAYMENT', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (isBuyer)
              SizedBox(
              width: double.infinity,
              child: BouncingButton(
                onPressed: _isCancelling
                    ? null
                    : () async {
                        setState(() => _isCancelling = true);
                        try {
                          await SupabaseService.instance.client.functions.invoke(
                            'cancel-order',
                            body: {'order_id': order['id']},
                          );
                          // The Realtime listener will automatically update the UI when the status changes
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to cancel order: $e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isCancelling = false);
                        }
                      },
                backgroundColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                borderRadius: 16,
                border: Border.all(color: isDark ? Colors.white24 : Colors.black12),
                child: _isCancelling
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('CANCEL ORDER', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
              ),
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
              isSeller 
                  ? 'The buyer has secured ₱${price.toStringAsFixed(2)} in escrow. You may now pack the item and dispatch it via Lalamove.'
                  : '₱${price.toStringAsFixed(2)} is locked in escrow. The seller has been notified to dispatch the item.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            if (isSeller)
              BouncingButton(
                onPressed: _isDispatching
                    ? null
                    : () async {
                        setState(() => _isDispatching = true);
                        try {
                          await SupabaseService.instance.client.functions.invoke(
                            'dispatch-lalamove',
                            body: {'order_id': order['id']},
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Lalamove Rider Dispatched Successfully!')),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to dispatch: $e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isDispatching = false);
                        }
                      },
                backgroundColor: const Color(0xFFF97316), // Lalamove orange
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                borderRadius: 100,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isDispatching
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(LucideIcons.truck, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(_isDispatching ? 'Dispatching...' : 'Dispatch Lalamove Now', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              )
            else
              BouncingButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    kIsWeb || !Platform.isIOS
                        ? MaterialPageRoute(builder: (context) => const MainNavigationScreen())
                        : CupertinoPageRoute(builder: (context) => const MainNavigationScreen()),
                    (route) => false,
                  );
                },
                backgroundColor: Colors.transparent,
                border: Border.all(color: isDark ? Colors.white24 : Colors.black12),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                borderRadius: 100,
                child: const Text('DISMISS', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        );
      case 'shipped':
        final shareUrl = order['shipping_share_url'] as String?;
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
              'Courier: ${order['courier_name'] ?? 'Lalamove'}\nTracking No: ${order['tracking_number'] ?? 'Pending'}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            if (order['shipping_driver_name'] != null && order['shipping_driver_name'].toString().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    const Text('RIDER DETAILS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.0)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(LucideIcons.userCircle, size: 20),
                        const SizedBox(width: 8),
                        Text(order['shipping_driver_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (order['shipping_driver_plate'] != null && order['shipping_driver_plate'].toString().isNotEmpty)
                      Text('Plate: ${order['shipping_driver_plate']}', style: const TextStyle(fontSize: 12)),
                    if (order['shipping_driver_phone'] != null && order['shipping_driver_phone'].toString().isNotEmpty)
                      Text('Contact: ${order['shipping_driver_phone']}', style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (shareUrl != null && shareUrl.isNotEmpty)
              BouncingButton(
                onPressed: () async {
                  final uri = Uri.parse(shareUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } else {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Could not open tracking link')),
                      );
                    }
                  }
                },
                backgroundColor: const Color(0xFFF97316),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                borderRadius: 100,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.map, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text('Track Lalamove Delivery', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
          ],
        );
      case 'delivered':
        final deliveryTime = order['delivered_at'] != null ? DateTime.parse(order['delivered_at']) : DateTime.parse(order['updated_at']);
        final localDelivery = deliveryTime.toLocal();
        final releaseTime = localDelivery.add(const Duration(hours: 48));
        final remaining = releaseTime.difference(DateTime.now());
        
        final isExpired = remaining.isNegative;
        final hours = remaining.inHours.clamp(0, 48).toString().padLeft(2, '0');
        final mins = (remaining.inMinutes % 60).clamp(0, 59).toString().padLeft(2, '0');

        return Column(
          children: [
            const Icon(LucideIcons.packageCheck, size: 48, color: Colors.indigo),
            const SizedBox(height: 24),
            const Text(
              'Package Delivered',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              isExpired
                  ? (isBuyer 
                      ? 'The inspection period has ended. The escrow funds will auto-release to the seller shortly.'
                      : 'The inspection period has ended. Your escrow payout will be released shortly.')
                  : (isBuyer
                      ? 'You have 48 hours to inspect your item before funds are released to the seller.'
                      : 'Awaiting buyer inspection. Your funds will auto-release in 48 hours, or sooner if the buyer marks the order as received.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            if (!isExpired && isBuyer) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.clock, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      'Auto-release in $hours\h $mins\m',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(LucideIcons.lightbulb, size: 16, color: Color(0xFFF59E0B)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tip: Record a quick unboxing video just in case you need to file a return.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            if (isBuyer) ...[
              BouncingButton(
                onPressed: _isCompleting ? null : () => _confirmOrderReceived(context, order['id']),
                backgroundColor: const Color(0xFF10B981),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                borderRadius: 100,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isCompleting 
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(LucideIcons.checkCircle, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(_isCompleting ? 'Finalizing...' : 'Order Received', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              BouncingButton(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => DisputeBottomSheet(orderId: order['id']),
                  );
                },
                backgroundColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: const Text(
                  'File a Dispute',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.red,
                  ),
                ),
              ),
            ],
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
      case 'cancelled_abandoned':
        return Column(
          children: [
            const Icon(LucideIcons.xCircle, size: 48, color: Colors.red),
            const SizedBox(height: 24),
            const Text(
              'Order Cancelled',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'The checkout timeframe has expired or was cancelled early. This order has been abandoned.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: BouncingButton(
                onPressed: () => Navigator.pop(context),
                backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
                padding: const EdgeInsets.symmetric(vertical: 16),
                borderRadius: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.arrowLeft, color: isDark ? Colors.white : Colors.black, size: 20),
                    const SizedBox(width: 8),
                    Text('GO BACK', style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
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

                        // Order Summary Panel (Items + Breakdown)
                        OrderSummaryPanel(order: order, isDark: isDark),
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
