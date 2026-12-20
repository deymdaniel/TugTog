import 'dart:io' show Platform;
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/widgets/bouncing_button.dart';
import 'package:tugtog/screens/main_navigation_screen.dart';

class PhasePaidEscrow extends StatefulWidget {
  final Map<String, dynamic> order;
  final bool isDark;
  final bool isBuyer;
  final bool isSeller;

  const PhasePaidEscrow({
    super.key,
    required this.order,
    required this.isDark,
    required this.isBuyer,
    required this.isSeller,
  });

  @override
  State<PhasePaidEscrow> createState() => _PhasePaidEscrowState();
}

class _PhasePaidEscrowState extends State<PhasePaidEscrow> {
  bool _isDispatching = false;

  @override
  Widget build(BuildContext context) {
    final double price = (widget.order['total_price_cents'] as int) / 100;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            LucideIcons.shieldCheck,
            size: 48,
            color: Color(0xFF10B981),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Escrow Locked & Secured',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          widget.isSeller
              ? 'The buyer has secured ₱${price.toStringAsFixed(2)} in escrow. You may now pack the item and dispatch it via Lalamove.'
              : '₱${price.toStringAsFixed(2)} is locked in escrow. The seller has been notified to dispatch the item.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
        const SizedBox(height: 24),
        if (widget.isSeller)
          BouncingButton(
            onPressed: _isDispatching
                ? null
                : () async {
                    setState(() => _isDispatching = true);
                    try {
                      await SupabaseService.instance.client.functions.invoke(
                        'dispatch-lalamove',
                        body: {'order_id': widget.order['id']},
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Lalamove Rider Dispatched Successfully!',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to dispatch: $e')),
                      );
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
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        LucideIcons.truck,
                        color: Colors.white,
                        size: 20,
                      ),
                const SizedBox(width: 8),
                Text(
                  _isDispatching ? 'Dispatching...' : 'Dispatch Lalamove Now',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          )
        else
          BouncingButton(
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                kIsWeb || !Platform.isIOS
                    ? MaterialPageRoute<void>(
                        builder: (context) => const MainNavigationScreen(),
                      )
                    : CupertinoPageRoute<void>(
                        builder: (context) => const MainNavigationScreen(),
                      ),
                (route) => false,
              );
            },
            backgroundColor: Colors.transparent,
            border: Border.all(
              color: widget.isDark ? Colors.white24 : Colors.black12,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            borderRadius: 100,
            child: const Text(
              'DISMISS',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }
}
