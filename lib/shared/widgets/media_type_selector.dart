// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_colors.dart';

class MediaTypeSelector extends StatefulWidget {
  final String selectedType;
  final ValueChanged<String> onChanged;

  const MediaTypeSelector({
    super.key,
    required this.selectedType,
    required this.onChanged,
  });

  @override
  State<MediaTypeSelector> createState() => _MediaTypeSelectorState();
}

class _MediaTypeSelectorState extends State<MediaTypeSelector> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.black.withValues(alpha: 0.05),
          width: 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / 3;
          const types = ['All', 'CD', 'Vinyl'];
          final selectedIndex = types.indexOf(widget.selectedType);

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragDown: (_) => setState(() => _isPressed = true),
            onHorizontalDragStart: (_) => setState(() => _isPressed = true),
            onHorizontalDragUpdate: (details) {
              final index = (details.localPosition.dx / itemWidth)
                  .floor()
                  .clamp(0, 2);
              if (widget.selectedType != types[index]) {
                HapticFeedback.selectionClick();
                widget.onChanged(types[index]);
              }
            },
            onHorizontalDragEnd: (_) => setState(() => _isPressed = false),
            onHorizontalDragCancel: () => setState(() => _isPressed = false),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  left: selectedIndex * itemWidth,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: AnimatedScale(
                    scale: _isPressed ? 0.90 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Container(
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: types.map((type) {
                    final isSelected = widget.selectedType == type;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => setState(() => _isPressed = true),
                        onTapUp: (_) => setState(() => _isPressed = false),
                        onTapCancel: () => setState(() => _isPressed = false),
                        onTap: () {
                          if (!isSelected) {
                            HapticFeedback.selectionClick();
                            widget.onChanged(type);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          alignment: Alignment.center,
                          child: Text(
                            type == 'All' ? 'All' : '${type}s',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
