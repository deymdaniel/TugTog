// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_colors.dart';

class BouncingButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color foregroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Border? border;

  const BouncingButton({
    super.key,
    required this.child,
    this.onPressed,
    this.backgroundColor,
    this.foregroundColor = Colors.white,
    this.padding = const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
    this.borderRadius = 16.0,
    this.border,
  });

  @override
  State<BouncingButton> createState() => _BouncingButtonState();
}

class _BouncingButtonState extends State<BouncingButton> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails details) {
    if (widget.onPressed != null) {
      HapticFeedback.lightImpact();
      setState(() => _isPressed = true);
    }
  }

  void _handleTapUp(TapUpDetails details) {
    if (widget.onPressed != null) {
      setState(() => _isPressed = false);
      widget.onPressed!();
    }
  }

  void _handleTapCancel() {
    if (widget.onPressed != null) setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDisabled = widget.onPressed == null;
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bgColor = widget.backgroundColor ?? AppColors.primary;

    return Semantics(
      button: true,
      enabled: !isDisabled,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        behavior: HitTestBehavior.opaque,
        child: AnimatedScale(
          scale: disableAnimations ? 1.0 : (_isPressed ? 0.95 : 1.0),
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: isDisabled ? 0.5 : 1.0,
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: Container(
              padding: widget.padding,
              decoration: BoxDecoration(
                color: bgColor,
                border: widget.border,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                boxShadow: [
                  if (!isDisabled && bgColor.a >= 1.0)
                    BoxShadow(
                      color: bgColor.withValues(alpha: 0.3),
                      blurRadius: _isPressed ? 4 : 12,
                      offset: _isPressed
                          ? const Offset(0, 2)
                          : const Offset(0, 6),
                    ),
                ],
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: widget.foregroundColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                child: Center(child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
