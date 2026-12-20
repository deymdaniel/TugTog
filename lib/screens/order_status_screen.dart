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
import 'package:tugtog/widgets/empty_state_view.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tugtog/widgets/dispute_bottom_sheet.dart';
import 'package:tugtog/widgets/order_status/order_summary_panel.dart';
import 'package:tugtog/widgets/order_status/phase_pending_payment.dart';
import 'package:tugtog/widgets/order_status/phase_paid_escrow.dart';
import 'package:tugtog/widgets/order_status/phase_shipped.dart';
import 'package:tugtog/widgets/order_status/phase_delivered.dart';
import 'package:tugtog/widgets/order_status/phase_terminal.dart';
import 'package:tugtog/widgets/order_status/status_stepper.dart';
import 'main_navigation_screen.dart';

class OrderStatusScreen extends StatefulWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  late Stream<List<Map<String, dynamic>>> _orderStream;
  bool _isDispatching = false;
  bool _isCompleting = false;
  bool _isCancelling = false;
  Timer? _timer;

  void _initOrderStream() {
    // Realtime streaming of order details
    _orderStream = SupabaseService.instance.client
        .from('orders')
        .stream(primaryKey: ['id'])
        .eq('id', widget.orderId);
  }

  @override
  void initState() {
    super.initState();
    _initOrderStream();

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
      case 'disputed':
      case 'refunded':
      case 'cancelled_abandoned':
        return PhaseTerminal(order: order, isDark: isDark);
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
        title: const Text(
          'ORDER TRACKER',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.0),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _orderStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyStateView(
              icon: LucideIcons.alertCircle,
              title: 'Unable to Load Order',
              message: 'Failed to load order: ${snapshot.error}',
              buttonText: 'Try Again',
              onButtonPressed: () => setState(_initOrderStream),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const EmptyStateView(
              icon: LucideIcons.packageX,
              title: 'Order Not Found',
              message: 'We could not find this order.',
            );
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
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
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
              ),
            ],
          );
        },
      ),
    );
  }
}
