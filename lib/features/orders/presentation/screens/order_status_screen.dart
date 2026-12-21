import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';
import 'package:tugtog/features/orders/presentation/widgets/order_summary_panel.dart';
import 'package:tugtog/features/orders/presentation/widgets/phase_pending_payment.dart';
import 'package:tugtog/features/orders/presentation/widgets/phase_paid_escrow.dart';
import 'package:tugtog/features/orders/presentation/widgets/phase_shipped.dart';
import 'package:tugtog/features/orders/presentation/widgets/phase_delivered.dart';
import 'package:tugtog/features/orders/presentation/widgets/phase_terminal.dart';
import 'package:tugtog/features/orders/presentation/widgets/status_stepper.dart';

class OrderStatusScreen extends StatefulWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  late Stream<List<Map<String, dynamic>>> _orderStream;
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

  Widget _buildStatusContent(
    String status,
    Map<String, dynamic> order,
    bool isDark,
    BuildContext context,
  ) {
    final isBuyer =
        order['buyer_id'] ==
        SupabaseService.instance.client.auth.currentUser?.id;
    final isSeller =
        order['seller_id'] ==
        SupabaseService.instance.client.auth.currentUser?.id;

    switch (status) {
      case 'pending_payment':
        return PhasePendingPayment(
          order: order,
          isDark: isDark,
          isBuyer: isBuyer,
          isSeller: isSeller,
        );
      case 'paid_escrow':
        return PhasePaidEscrow(
          order: order,
          isDark: isDark,
          isBuyer: isBuyer,
          isSeller: isSeller,
        );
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ORDER TRACKER',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 1.0,
          ),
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
                    padding: const EdgeInsets.all(24.0).copyWith(
                      bottom: BottomPadding.of(context, minimum: 24),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Core status content
                          AnimatedSwitcher(
                            duration: disableAnimations
                                ? AppMotion.fast
                                : AppMotion.normal,
                            switchInCurve: disableAnimations
                                ? AppMotion.easeColor
                                : AppMotion.easeOut,
                            switchOutCurve: disableAnimations
                                ? AppMotion.easeColor
                                : AppMotion.easeOut,
                            transitionBuilder: (child, animation) {
                              final fade = FadeTransition(
                                opacity: animation,
                                child: child,
                              );
                              if (disableAnimations) return fade;
                              return ScaleTransition(
                                scale: Tween<double>(
                                  begin: 0.97,
                                  end: 1.0,
                                ).animate(animation),
                                child: fade,
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey<String>(status),
                              child: _buildStatusContent(
                                status,
                                order,
                                isDark,
                                context,
                              ),
                            ),
                          ),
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
