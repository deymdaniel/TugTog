import 'dart:ui';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BatchActionBar extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (selectedCount == 0) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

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
              onTap: onClearSelection,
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
            '$selectedCount Selected',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const Spacer(),
          _BatchActionButton(
            icon: LucideIcons.tag,
            label: 'Price',
            onTap: onEditPrice,
          ),
          const SizedBox(width: 4),
          _BatchActionButton(
            icon: LucideIcons.star,
            label: 'Condition',
            onTap: onEditCondition,
          ),
          const SizedBox(width: 4),
          _BatchActionButton(
            icon: LucideIcons.trash2,
            label: 'Delete',
            color: Colors.redAccent,
            onTap: onDelete,
          ),
        ],
      ),
    );

    return Positioned(
      bottom: 24,
      left: 16,
      right: 16,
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
  }
}

class _BatchActionButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final defaultColor = isDark ? Colors.white70 : Colors.black87;
    final itemColor = color ?? defaultColor;

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: itemColor),
                const SizedBox(height: 4),
                Text(
                  label,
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
    );
  }
}
