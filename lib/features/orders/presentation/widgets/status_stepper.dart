// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/shared/widgets/edgy.dart';

class StatusStepper extends StatelessWidget {
  final String currentStatus;
  final bool isDark;

  const StatusStepper({
    super.key,
    required this.currentStatus,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    // Standard linear flow
    final steps = [
      {
        'status': 'pending_payment',
        'label': 'Checkout',
        'icon': LucideIcons.shoppingBag,
      },
      {
        'status': 'paid_escrow',
        'label': 'Locked',
        'icon': LucideIcons.shieldCheck,
      },
      {'status': 'shipped', 'label': 'Shipped', 'icon': LucideIcons.truck},
      {
        'status': 'delivered',
        'label': 'Delivered',
        'icon': LucideIcons.packageCheck,
      },
      {
        'status': 'completed',
        'label': 'Completed',
        'icon': LucideIcons.checkCircle2,
      },
    ];

    int currentIndex = steps.indexWhere((s) => s['status'] == currentStatus);
    bool isErrorState = false;
    Color errorColor = Colors.red;

    if (currentIndex == -1) {
      if (currentStatus == 'disputed') {
        currentIndex = 3;
        isErrorState = true;
        errorColor = Colors.red;
      } else if (currentStatus == 'refunded') {
        currentIndex = 4;
        isErrorState = true;
        errorColor = Colors.orange;
      } else if (currentStatus == 'cancelled_abandoned') {
        currentIndex = 0;
        isErrorState = true;
        errorColor = Colors.red;
      }
    }

    return Edgy(
      axis: Axis.horizontal,
      fadeStart: false,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(steps.length, (index) {
          final step = steps[index];
          final isCompleted = currentIndex > index;
          final isActive = currentIndex == index;

          Color pillColor;
          Color iconColor;

          if (isActive) {
            if (isErrorState) {
              pillColor = errorColor.withValues(alpha: 0.15);
              iconColor = errorColor;
            } else {
              pillColor = isDark
                  ? AppColors.darkPrimary.withValues(alpha: 0.15)
                  : AppColors.primary.withValues(alpha: 0.1);
              iconColor = isDark ? AppColors.darkPrimary : AppColors.primary;
            }
          } else if (isCompleted) {
            pillColor = const Color(0xFF10B981).withValues(alpha: 0.1);
            iconColor = const Color(0xFF10B981);
          } else {
            pillColor = isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.05);
            iconColor = isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary;
          }

          // Add a connecting line before the pill (except for the first item)
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index > 0)
                Container(
                  width: 16,
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: isCompleted || isActive
                        ? (isErrorState && isActive
                              ? errorColor.withValues(alpha: 0.5)
                              : const Color(0xFF10B981).withValues(alpha: 0.5))
                        : (isDark ? Colors.white10 : Colors.black12),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              AnimatedContainer(
                duration: AppMotion.normal,
                curve: AppMotion.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(100), // Concentric radii
                  border: Border.all(
                    color: isActive
                        ? iconColor.withValues(alpha: 0.5)
                        : Colors.transparent,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(step['icon'] as IconData, size: 16, color: iconColor),
                    if (isActive) ...[
                      const SizedBox(width: 8),
                      Text(
                        isErrorState
                            ? currentStatus.toUpperCase().replaceAll('_', ' ')
                            : step['label'] as String,
                        style: TextStyle(
                          color: iconColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        }),
      ),
      ),
    );
  }
}
