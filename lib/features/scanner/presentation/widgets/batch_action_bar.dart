import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_motion.dart';

class BatchActionBar extends StatefulWidget {
  final int selectedCount;
  final VoidCallback onClearSelection;
  final VoidCallback onEditPrice;
  final VoidCallback onEditCondition;
  final VoidCallback onDelete;

  const BatchActionBar({
    super.key,
    required this.selectedCount,
    required this.onClearSelection,
    required this.onEditPrice,
    required this.onEditCondition,
    required this.onDelete,
  });

  @override
  State<BatchActionBar> createState() => _BatchActionBarState();
}

class _BatchActionBarState extends State<BatchActionBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  int _displayedCount = 0;

  @override
  void initState() {
    super.initState();
    _displayedCount = widget.selectedCount > 0 ? widget.selectedCount : 0;
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
      reverseDuration: AppMotion.fast,
      value: widget.selectedCount > 0 ? 1.0 : 0.0,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeOut,
      reverseCurve: AppMotion.easeOut,
    );
    _controller.addStatusListener((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant BatchActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCount > 0) {
      _displayedCount = widget.selectedCount;
      if (_controller.status != AnimationStatus.forward &&
          _controller.status != AnimationStatus.completed) {
        _controller.forward();
      }
    } else if (_controller.status != AnimationStatus.reverse &&
        _controller.status != AnimationStatus.dismissed) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isDismissed && widget.selectedCount == 0) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final barContent = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: highContrast
            ? (isDark ? const Color(0xFF18181B) : Colors.white)
            : (isDark
                  ? const Color(0xFF18181B).withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.9)),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: highContrast
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white24 : Colors.black12),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Clear selection',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onClearSelection,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.x, size: 16),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$_displayedCount Selected',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const Spacer(),
          _BatchActionButton(
            icon: LucideIcons.tag,
            label: 'Price',
            onTap: widget.onEditPrice,
          ),
          const SizedBox(width: 4),
          _BatchActionButton(
            icon: LucideIcons.star,
            label: 'Condition',
            onTap: widget.onEditCondition,
          ),
          const SizedBox(width: 4),
          _BatchActionButton(
            icon: LucideIcons.trash2,
            label: 'Delete',
            color: Colors.redAccent,
            onTap: widget.onDelete,
          ),
        ],
      ),
    );

    final animatedBar = disableAnimations
        ? FadeTransition(
            opacity: _curved,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: barContent,
            ),
          )
        : SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1.5),
              end: Offset.zero,
            ).animate(_curved),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: highContrast
                  ? barContent
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: barContent,
                    ),
            ),
          );

    return Positioned(
      bottom: 24,
      left: 16,
      right: 16,
      child: IgnorePointer(
        ignoring: widget.selectedCount == 0,
        child: animatedBar,
      ),
    );
  }
}

class _BatchActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _BatchActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  State<_BatchActionButton> createState() => _BatchActionButtonState();
}

class _BatchActionButtonState extends State<_BatchActionButton> {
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final defaultColor = isDark ? Colors.white70 : Colors.black87;
    final itemColor = widget.color ?? defaultColor;

    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        child: AnimatedScale(
          scale: (disableAnimations || !_isPressed) ? 1.0 : 0.96,
          duration: disableAnimations ? Duration.zero : AppMotion.press,
          curve: AppMotion.easeOut,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: 20, color: itemColor),
                  const SizedBox(height: 4),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: itemColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
