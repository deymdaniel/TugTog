import 'dart:async';
import 'dart:ui' show ImageFilter;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';

class AppSnackBar {
  static void show(
    BuildContext context, {
    required String message,
    bool isError = false,
    IconData? icon,
    String? actionLabel,
    VoidCallback? onActionPressed,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

    // Dismiss existing snackbars immediately for premium high-velocity responsiveness
    ScaffoldMessenger.of(context).clearSnackBars();

    final Color backgroundColor = AppColors.glassFill(context, alpha: 0.8);
    final Color borderColor = AppColors.glassBorder(context);

    final Color textColor = isDark ? Colors.white : Colors.black87;

    final IconData defaultIcon = isError
        ? LucideIcons.alertTriangle
        : LucideIcons.checkCircle;

    if (isError) {
      HapticsHelper.error();
    } else {
      HapticsHelper.success();
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: EdgeInsets.zero,
        duration: const Duration(
          seconds: 4,
        ), // slightly longer to allow action interaction
        content: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: highContrast ? 0.0 : 8.0,
              sigmaY: highContrast ? 0.0 : 8.0,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(
                    icon ?? defaultIcon,
                    color: isError
                        ? Colors.redAccent
                        : (isDark ? AppColors.darkPrimary : AppColors.primary),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                        height: 1.2,
                      ),
                    ),
                  ),
                  if (actionLabel != null && onActionPressed != null) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        onActionPressed();
                        ScaffoldMessenger.of(context).clearSnackBars();
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: isDark
                            ? AppColors.darkPrimary
                            : AppColors.primary,
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),
                      child: Text(actionLabel.toUpperCase()),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static void showTopNotification(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color textColor = isDark ? Colors.white : Colors.black87;

    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final highContrast = MediaQuery.highContrastOf(overlayContext);
        final Color backgroundColor = AppColors.glassFill(
          overlayContext,
          alpha: 0.95,
        );
        final Color borderColor = AppColors.glassBorder(overlayContext);

        return Positioned(
          top: MediaQuery.paddingOf(overlayContext).top + 16,
          left: 16,
          right: 16,
          child: _AnimatedTopNotification(
            onDismissed: () {
              if (overlayEntry.mounted) {
                overlayEntry.remove();
              }
            },
            builder: (dismiss) => Material(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: highContrast ? 0.0 : 8.0,
                    sigmaY: highContrast ? 0.0 : 8.0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor, width: 1.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.25 : 0.08,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.bellRing,
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.primary,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                message,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: textColor.withValues(alpha: 0.8),
                                  height: 1.2,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          icon: Icon(
                            LucideIcons.x,
                            size: 20,
                            color: textColor.withValues(alpha: 0.5),
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: dismiss,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    Overlay.of(context).insert(overlayEntry);
  }
}

class _AnimatedTopNotification extends StatefulWidget {
  const _AnimatedTopNotification({
    required this.onDismissed,
    required this.builder,
  });

  final VoidCallback onDismissed;
  final Widget Function(VoidCallback dismiss) builder;

  @override
  State<_AnimatedTopNotification> createState() =>
      _AnimatedTopNotificationState();
}

class _AnimatedTopNotificationState extends State<_AnimatedTopNotification>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  Timer? _autoDismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
      reverseDuration: AppMotion.fast,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeOut,
      reverseCurve: AppMotion.easeOut,
    );
    _controller.forward();
    _autoDismissTimer = Timer(const Duration(seconds: 4), _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing) return;
    _isDismissing = true;
    _autoDismissTimer?.cancel();
    if (mounted) {
      await _controller.reverse();
    }
    widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return FadeTransition(
        opacity: _curved,
        child: widget.builder(_dismiss),
      );
    }
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, -1.5),
        end: Offset.zero,
      ).animate(_curved),
      child: widget.builder(_dismiss),
    );
  }
}
