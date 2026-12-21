// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/features/orders/presentation/widgets/dispute_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/spring_bottom_sheet.dart';

class PhaseDelivered extends StatefulWidget {
  final Map<String, dynamic> order;
  final bool isDark;
  final bool isBuyer;

  const PhaseDelivered({
    super.key,
    required this.order,
    required this.isDark,
    required this.isBuyer,
  });

  @override
  State<PhaseDelivered> createState() => _PhaseDeliveredState();
}

class _PhaseDeliveredState extends State<PhaseDelivered> {
  bool _isCompleting = false;

  Future<void> _confirmOrderReceived(
    BuildContext context,
    String orderId,
  ) async {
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
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
            ),
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (!mounted) return;
      setState(() => _isCompleting = true);
      try {
        await SupabaseService.instance.client.rpc<void>(
          'rpc_release_escrow_to_seller',
          params: {'p_order_id': orderId},
        );
        if (!context.mounted) return;
        HapticsHelper.success();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order marked as received! Funds released.'),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error releasing escrow: $e')));
      } finally {
        if (mounted) setState(() => _isCompleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveryTime = widget.order['delivered_at'] != null
        ? DateTime.parse(widget.order['delivered_at'] as String)
        : DateTime.parse(widget.order['updated_at'] as String);
    final localDelivery = deliveryTime.toLocal();
    final releaseTime = localDelivery.add(const Duration(hours: 48));
    final remaining = releaseTime.difference(DateTime.now());

    final isExpired = remaining.isNegative;
    final hours = remaining.inHours.clamp(0, 48).toString().padLeft(2, '0');
    final mins = (remaining.inMinutes % 60)
        .clamp(0, 59)
        .toString()
        .padLeft(2, '0');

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
              ? (widget.isBuyer
                    ? 'The inspection period has ended. The escrow funds will auto-release to the seller shortly.'
                    : 'The inspection period has ended. Your escrow payout will be released shortly.')
              : (widget.isBuyer
                    ? 'You have 48 hours to inspect your item before funds are released to the seller.'
                    : 'Awaiting buyer inspection. Your funds will auto-release in 48 hours, or sooner if the buyer marks the order as received.'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: widget.isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        if (!isExpired && widget.isBuyer) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF27272A)
                  : const Color(0xFFF4F4F5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.clock,
                  size: 16,
                  color: widget.isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Auto-release in ${hours}h ${mins}m',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                LucideIcons.lightbulb,
                size: 16,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tip: Record a quick unboxing video just in case you need to file a return.',
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        if (widget.isBuyer) ...[
          BouncingButton(
            onPressed: _isCompleting
                ? null
                : () => _confirmOrderReceived(
                    context,
                    widget.order['id'] as String,
                  ),
            backgroundColor: const Color(0xFF10B981),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            borderRadius: 100,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _isCompleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        LucideIcons.checkCircle,
                        color: Colors.white,
                        size: 20,
                      ),
                const SizedBox(width: 8),
                Text(
                  _isCompleting ? 'Finalizing...' : 'Order Received',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          BouncingButton(
            onPressed: () {
              showSpringBottomSheet<void>(
                context: context,
                useSheetContainer: false,
                builder: (context) =>
                    DisputeBottomSheet(orderId: widget.order['id'] as String),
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
  }
}
