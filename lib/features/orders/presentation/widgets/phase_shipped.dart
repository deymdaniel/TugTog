// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:url_launcher/url_launcher.dart';

class PhaseShipped extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool isDark;

  const PhaseShipped({super.key, required this.order, required this.isDark});

  @override
  Widget build(BuildContext context) {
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
          style: TextStyle(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        if (order['shipping_driver_name'] != null &&
            order['shipping_driver_name'].toString().isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white10
                  : Colors.black.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Text(
                  'RIDER DETAILS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.userCircle, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      order['shipping_driver_name'] as String? ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (order['shipping_driver_plate'] != null &&
                    order['shipping_driver_plate'].toString().isNotEmpty)
                  Text(
                    'Plate: ${order['shipping_driver_plate']}',
                    style: const TextStyle(fontSize: 12),
                  ),
                if (order['shipping_driver_phone'] != null &&
                    order['shipping_driver_phone'].toString().isNotEmpty)
                  Text(
                    'Contact: ${order['shipping_driver_phone']}',
                    style: const TextStyle(fontSize: 12),
                  ),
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
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not open tracking link')),
                );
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
                Text(
                  'Track Lalamove Delivery',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
