// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';

class PhaseTerminal extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool isDark;

  const PhaseTerminal({super.key, required this.order, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String;
    final secondaryColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    switch (status) {
      case 'completed':
        return Column(
          children: [
            const _CompletedCheckIcon(),
            const SizedBox(height: 24),
            const Text(
              'Transaction Completed',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Escrow funds released to the seller. Thank you for using TugTog!',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondaryColor, fontSize: 13),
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
            Text(
              'Funds are held in escrow pending mediation. Please check dispute logs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondaryColor, fontSize: 13),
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
            Text(
              'Funds have been returned to your original payment method.',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondaryColor, fontSize: 13),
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
            Text(
              'The checkout timeframe has expired or was cancelled early. This order has been abandoned.',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondaryColor, fontSize: 13),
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

class _CompletedCheckIcon extends StatefulWidget {
  const _CompletedCheckIcon();

  @override
  State<_CompletedCheckIcon> createState() => _CompletedCheckIconState();
}

class _CompletedCheckIconState extends State<_CompletedCheckIcon>
    with SingleTickerProviderStateMixin {
  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 20,
  );

  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.animateTo(
        1.0,
        duration: AppMotion.normal,
        curve: AppMotion.easeColor,
      );
    } else {
      _controller.animateWith(
        SpringSimulation(_spring, 0.0, 1.0, 0.0, snapToEnd: true),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    const icon = Icon(
      LucideIcons.checkCircle2,
      size: 48,
      color: Color(0xFF10B981),
    );
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final value = _controller.value;
        final faded = Opacity(opacity: value.clamp(0.0, 1.0), child: child);
        if (disableAnimations) return faded;
        return Transform.scale(scale: 0.90 + (0.10 * value), child: faded);
      },
      child: icon,
    );
  }
}
