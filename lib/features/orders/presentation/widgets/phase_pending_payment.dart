import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:url_launcher/url_launcher.dart';

class PhasePendingPayment extends StatefulWidget {
  final Map<String, dynamic> order;
  final bool isDark;
  final bool isBuyer;
  final bool isSeller;

  const PhasePendingPayment({
    super.key,
    required this.order,
    required this.isDark,
    required this.isBuyer,
    required this.isSeller,
  });

  @override
  State<PhasePendingPayment> createState() => _PhasePendingPaymentState();
}

class _PhasePendingPaymentState extends State<PhasePendingPayment> {
  bool _isCancelling = false;

  @override
  Widget build(BuildContext context) {
    final createdAt = DateTime.parse(
      widget.order['created_at'] as String,
    ).toLocal();
    final expiresAt = createdAt.add(const Duration(minutes: 10));
    final remaining = expiresAt.difference(DateTime.now());

    final isExpired = remaining.isNegative;
    final mins = remaining.inMinutes.clamp(0, 10).toString().padLeft(2, '0');
    final secs = (remaining.inSeconds % 60)
        .clamp(0, 59)
        .toString()
        .padLeft(2, '0');
    final checkoutUrl = widget.order['checkout_url'] as String?;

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
                    : (widget.isDark
                          ? Colors.black.withValues(alpha: 0.3)
                          : Colors.white.withValues(alpha: 0.5)),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isExpired
                      ? Colors.red.withValues(alpha: 0.5)
                      : Colors.white24,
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
                      color: isExpired
                          ? Colors.red
                          : (widget.isDark
                                ? AppColors.darkPrimary
                                : AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$mins:$secs',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      color: isExpired
                          ? Colors.red
                          : (widget.isDark
                                ? AppColors.darkForeground
                                : AppColors.foreground),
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
          widget.isSeller
              ? 'The buyer is currently completing the payment. Please wait.'
              : (isExpired
                    ? 'Your lock on this item has expired. The order will be cancelled shortly.'
                    : 'Please complete the payment. If you accidentally closed the browser, you can resume below.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
        const SizedBox(height: 24),
        if (widget.isBuyer && !isExpired && checkoutUrl != null)
          SizedBox(
            width: double.infinity,
            child: BouncingButton(
              onPressed: () async {
                final uri = Uri.parse(checkoutUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              backgroundColor: widget.isDark
                  ? AppColors.darkPrimary
                  : AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              borderRadius: 16,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.creditCard, size: 20, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'RESUME PAYMENT',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (widget.isBuyer)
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
                          body: {'order_id': widget.order['id']},
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to cancel order: $e')),
                        );
                      } finally {
                        if (mounted) setState(() => _isCancelling = false);
                      }
                    },
              backgroundColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              borderRadius: 16,
              border: Border.all(
                color: widget.isDark ? Colors.white24 : Colors.black12,
              ),
              child: _isCancelling
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'CANCEL ORDER',
                      style: TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}
