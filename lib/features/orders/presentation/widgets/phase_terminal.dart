// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';

class PhaseTerminal extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool isDark;

  const PhaseTerminal({super.key, required this.order, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String;

    switch (status) {
      case 'completed':
        return const Column(
          children: [
            Icon(LucideIcons.checkCircle2, size: 48, color: Color(0xFF10B981)),
            SizedBox(height: 24),
            Text(
              'Transaction Completed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Escrow funds released to the seller. Thank you for using TugTog!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'disputed':
        return const Column(
          children: [
            Icon(LucideIcons.shieldAlert, size: 48, color: Colors.red),
            SizedBox(height: 24),
            Text(
              'Order Disputed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Funds are held in escrow pending mediation. Please check dispute logs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        );
      case 'refunded':
        return const Column(
          children: [
            Icon(LucideIcons.refreshCw, size: 48, color: Colors.orange),
            SizedBox(height: 24),
            Text(
              'Order Refunded',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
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
                    Icon(
                      LucideIcons.arrowLeft,
                      color: isDark ? Colors.white : Colors.black,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'GO BACK',
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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
}
