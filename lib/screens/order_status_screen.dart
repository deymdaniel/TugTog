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
import 'package:tugtog/widgets/order_status/phase_pending_payment.dart';
import 'package:tugtog/widgets/order_status/phase_paid_escrow.dart';
import 'package:tugtog/widgets/order_status/phase_shipped.dart';
import 'package:tugtog/widgets/order_status/phase_delivered.dart';
import 'package:tugtog/widgets/order_status/status_stepper.dart';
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

  Widget _buildStatusContent(String status, Map<String, dynamic> order, bool isDark, BuildContext context) {
    final double price = (order['total_price_cents'] as int) / 100;
    final isBuyer = order['buyer_id'] == SupabaseService.instance.client.auth.currentUser?.id;
    final isSeller = order['seller_id'] == SupabaseService.instance.client.auth.currentUser?.id;
    
    switch (status) {
      case 'pending_payment':
        return PhasePendingPayment(order: order, isDark: isDark, isBuyer: isBuyer, isSeller: isSeller);
      case 'paid_escrow':
        return PhasePaidEscrow(order: order, isDark: isDark, isBuyer: isBuyer, isSeller: isSeller);
      case 'shipped':
        return PhaseShipped(order: order, isDark: isDark);
      case 'delivered':
        return PhaseDelivered(order: order, isDark: isDark, isBuyer: isBuyer);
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
              StatusStepper(currentStatus: status, isDark: isDark),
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
