// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';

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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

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
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: 1 / types.length,
                      heightFactor: 1.0,
                      child: AnimatedSlide(
                        offset: Offset(selectedIndex.toDouble(), 0),
                        duration: disableAnimations
                            ? Duration.zero
                            : AppMotion.normal,
                        curve: AppMotion.easeInOut,
                        child: AnimatedScale(
                          scale: (disableAnimations || !_isPressed)
                              ? 1.0
                              : 0.90,
                          duration: disableAnimations
                              ? Duration.zero
                              : AppMotion.press,
                          curve: AppMotion.easeOut,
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
                    ),
                  ),
                ),
                Row(
                  children: types.map((type) {
                    final isSelected = widget.selectedType == type;
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label: '$type format filter',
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
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary),
                              ),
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
