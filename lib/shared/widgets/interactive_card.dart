// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_motion.dart';

class InteractiveCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double scaleDownTo;

  const InteractiveCard({
    super.key,
    required this.child,
    required this.onTap,
    this.scaleDownTo = 0.96,
  });

  @override
  State<InteractiveCard> createState() => _InteractiveCardState();
}

class _InteractiveCardState extends State<InteractiveCard> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails details) {
    HapticFeedback.lightImpact();
    setState(() => _isPressed = true);
  }

  void _handleTapUp(TapUpDetails details) {
    setState(() => _isPressed = false);
    widget.onTap();
  }

  void _handleTapCancel() {
    setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: disableAnimations
            ? 1.0
            : (_isPressed ? widget.scaleDownTo : 1.0),
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 100),
        curve: AppMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}
