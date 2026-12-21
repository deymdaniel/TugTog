import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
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

  Future<void> _confirmCancelOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: const Text(
          'Are you sure you want to cancel this order? Your item lock will be released immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Order'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await SupabaseService.instance.client.functions.invoke(
        'cancel-order',
        body: {'order_id': widget.order['id']},
      );
    } catch (e) {
      if (!mounted) return;
      HapticsHelper.error();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to cancel order: $e')));
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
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

    final timerCard = Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      decoration: BoxDecoration(
        color: isExpired
            ? Colors.red.withValues(alpha: highContrast ? 0.2 : 0.1)
            : highContrast
            ? (widget.isDark ? AppColors.darkSurface : Colors.white)
            : (widget.isDark
                  ? Colors.black.withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isExpired
              ? Colors.red.withValues(alpha: highContrast ? 0.8 : 0.5)
              : (highContrast
                    ? (widget.isDark ? Colors.white38 : Colors.black38)
                    : Colors.white24),
          width: highContrast ? 1.0 : 0.5,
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
                  : (widget.isDark ? AppColors.darkPrimary : AppColors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isExpired
                  ? Colors.red
                  : (widget.isDark
                        ? AppColors.darkForeground
                        : AppColors.foreground),
            ),
          ),
        ],
      ),
    );

    return Column(
      children: [
        // Glassmorphic Countdown Timer
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: highContrast
              ? timerCard
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                  child: timerCard,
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
          style: TextStyle(
            color: widget.isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
            fontSize: 13,
          ),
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
              onPressed: _isCancelling ? null : _confirmCancelOrder,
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
                  : Text(
                      'CANCEL ORDER',
                      style: TextStyle(
                        color: widget.isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}
