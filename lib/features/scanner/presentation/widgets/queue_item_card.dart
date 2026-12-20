import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/services/supabase_service.dart';

class QueueItemCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final bool isSelected;
  final bool isSelectionMode;
  final bool isInvalid;
  final bool isPro;
  final VoidCallback? onSplit;
  final VoidCallback onSelect;
  final VoidCallback onLongPress;
  final VoidCallback onPriceTapped;
  final VoidCallback onConditionTapped;
  final VoidCallback onPhotoTapped;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const QueueItemCard({
    super.key,
    required this.item,
    required this.isSelected,
    required this.isSelectionMode,
    required this.isInvalid,
    required this.isPro,
    this.onSplit,
    required this.onSelect,
    required this.onLongPress,
    required this.onPriceTapped,
    required this.onConditionTapped,
    required this.onPhotoTapped,
    required this.onDelete,
    required this.onTap,
  });

  @override
  State<QueueItemCard> createState() => _QueueItemCardState();
}

class _QueueItemCardState extends State<QueueItemCard> {
  double _dismissProgress = 0.0;
  bool _dismissThresholdReached = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;

    final data =
        (widget.item['data'] as Map<dynamic, dynamic>?) ?? <dynamic, dynamic>{};
    final int quantity = (widget.item['quantity'] as int?) ?? 1;
    final results = data['results'] as List<dynamic>?;
    final result = (results != null && results.isNotEmpty)
        ? results.first as Map<dynamic, dynamic>
        : <dynamic, dynamic>{};

    // Parse title and artist
    final String fullTitle = result['title'] as String? ?? 'Unknown Release';
    String parsedTitle = fullTitle;
    String parsedArtist = 'Unknown Artist';
    if (fullTitle.contains(' - ')) {
      final parts = fullTitle.split(' - ');
      parsedArtist = parts.first.trim();
      parsedTitle = parts.sublist(1).join(' - ').trim();
    }

    final String titleText =
        (widget.item['title'] as String?)?.isNotEmpty == true
        ? widget.item['title'] as String
        : parsedTitle;
    final String artistText =
        (widget.item['artist'] as String?)?.isNotEmpty == true
        ? widget.item['artist'] as String
        : parsedArtist;

    final coverUrl = result['cover_image'] as String?;

    final String rawCondition = widget.item['condition'] as String? ?? 'Grade';
    final String compactCondition = rawCondition.contains('(')
        ? rawCondition.split('(').last.replaceAll(')', '').trim()
        : rawCondition;

    Color backgroundColor;
    Color borderColor;

    if (widget.isSelected) {
      backgroundColor = AppColors.primary.withValues(alpha: 0.15);
      borderColor = AppColors.primary;
    } else if (widget.isInvalid) {
      backgroundColor = Colors.redAccent.withValues(alpha: 0.05);
      borderColor = Colors.redAccent;
    } else {
      backgroundColor = isDark
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.black.withValues(alpha: 0.03);
      borderColor = isDark
          ? Colors.white10
          : Colors.black.withValues(alpha: 0.05);
    }

    final cardWidget = GestureDetector(
      onTap: widget.isSelectionMode ? widget.onSelect : widget.onTap,
      onLongPress: widget.onLongPress,
      child: Container(
        padding: EdgeInsets.all(widget.isSelected ? 11 : 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            bottomLeft: const Radius.circular(16),
            topRight: Radius.circular(
              (16.0 * (1.0 - _dismissProgress * 20)).clamp(0.0, 16.0),
            ),
            bottomRight: Radius.circular(
              (16.0 * (1.0 - _dismissProgress * 20)).clamp(0.0, 16.0),
            ),
          ),
          border: Border.all(
            color: borderColor,
            width: widget.isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Checkbox (Selection Mode Only)
            if (widget.isSelectionMode)
              GestureDetector(
                onTap: widget.onSelect,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: widget.isSelected
                          ? AppColors.primary
                          : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        width: 2,
                      ),
                    ),
                    child: widget.isSelected
                        ? const Icon(
                            LucideIcons.check,
                            size: 14,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ),

            if (widget.item['status'] == 'loading')
              Expanded(child: ShimmerPlaceholder(isDark: isDark))
            else if (widget.item['status'] == 'failed')
              Expanded(
                child: FailedPlaceholder(item: widget.item, isDark: isDark),
              )
            else ...[
              // Image with Qty Overlay
              Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: widget.item['custom_image'] != null
                        ? Image.file(
                            File(widget.item['custom_image'] as String),
                            width: 60,
                            height: 60,
                            cacheWidth: 120,
                            cacheHeight: 120,
                            fit: BoxFit.cover,
                          )
                        : (coverUrl != null
                              ? Image.network(
                                  coverUrl,
                                  headers: SupabaseService.instance.authHeaders,
                                  width: 60,
                                  height: 60,
                                  cacheWidth: 120,
                                  cacheHeight: 120,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 60,
                                    height: 60,
                                    color: Colors.grey,
                                  ),
                                )
                              : Container(
                                  width: 60,
                                  height: 60,
                                  color: Colors.grey,
                                )),
                  ),
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: widget.onPhotoTapped,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.black.withValues(alpha: 0.3),
                          ),
                          child: const Icon(
                            LucideIcons.camera,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (quantity > 1)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: primaryColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF18181B)
                                : Colors.white,
                            width: 1.5,
                          ),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        child: Center(
                          child: Text(
                            '$quantity',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleText,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      artistText,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        // Media Type Badge
                        if (widget.item['media_type'] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark ? Colors.white24 : Colors.black12,
                              ),
                            ),
                            child: Text(
                              widget.item['media_type'] as String,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ),

                        // Price Chip (Inline Editable)
                        GestureDetector(
                          onTap: widget.onPriceTapped,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: widget.item['price'] != null
                                  ? AppColors.primary.withValues(alpha: 0.15)
                                  : Colors.redAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: widget.item['price'] != null
                                    ? (isDark ? Colors.white24 : Colors.black12)
                                    : Colors.redAccent.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.item['price'] != null
                                      ? '₱${widget.item['price']}'
                                      : 'Price',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: widget.item['price'] != null
                                        ? (isDark
                                              ? Colors.white70
                                              : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 10,
                                  color: widget.item['price'] != null
                                      ? (isDark
                                            ? Colors.white70
                                            : Colors.black87)
                                      : Colors.redAccent,
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Condition Chip (Inline Editable)
                        GestureDetector(
                          onTap: widget.onConditionTapped,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: widget.item['condition'] != null
                                  ? AppColors.primary.withValues(alpha: 0.15)
                                  : Colors.redAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: widget.item['condition'] != null
                                    ? (isDark ? Colors.white24 : Colors.black12)
                                    : Colors.redAccent.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.item['condition'] != null
                                      ? compactCondition
                                      : 'Grade',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: widget.item['condition'] != null
                                        ? (isDark
                                              ? Colors.white70
                                              : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 10,
                                  color: widget.item['condition'] != null
                                      ? (isDark
                                            ? Colors.white70
                                            : Colors.black87)
                                      : Colors.redAccent,
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Grading method text and inline split chip removed in layout update
                      ],
                    ),
                  ],
                ),
              ),

              if (widget.isPro && quantity > 1 && widget.onSplit != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onSplit!();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: primaryColor.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.scissors,
                            size: 12,
                            color: primaryColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Split',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (!widget.isSelectionMode)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ],
        ),
      ),
    );

    if (widget.isSelectionMode) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: cardWidget,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: Key(widget.item['id']?.toString() ?? UniqueKey().toString()),
        direction: DismissDirection.endToStart,
        background: const SizedBox.shrink(),
        onUpdate: (details) {
          if (details.reached != _dismissThresholdReached) {
            setState(() {
              _dismissThresholdReached = details.reached;
            });
            if (details.reached) {
              HapticFeedback.mediumImpact();
            } else {
              HapticFeedback.lightImpact();
            }
          }
          setState(() {
            _dismissProgress = details.progress;
          });
        },
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.redAccent.withValues(alpha: 0.4),
                Colors.redAccent.withValues(alpha: 0.95),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.redAccent.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: AnimatedScale(
            scale: _dismissThresholdReached ? 1.25 : 1.0,
            duration: const Duration(milliseconds: 150),
            child: AnimatedRotation(
              turns: _dismissThresholdReached ? -0.05 : 0.0,
              duration: const Duration(milliseconds: 150),
              child: Icon(
                LucideIcons.trash2,
                color: _dismissThresholdReached
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.7),
                size: 24,
              ),
            ),
          ),
        ),
        onDismissed: (_) {
          widget.onDelete();
        },
        child: Opacity(
          opacity: (1.0 - _dismissProgress).clamp(0.1, 1.0),
          child: cardWidget,
        ),
      ),
    );
  }
}

class ShimmerPlaceholder extends StatelessWidget {
  final bool isDark;

  const ShimmerPlaceholder({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: isDark
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.black.withValues(alpha: 0.05),
      highlightColor: isDark
          ? Colors.white.withValues(alpha: 0.15)
          : Colors.black.withValues(alpha: 0.15),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.grey,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 60,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.grey,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 40,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.grey,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FailedPlaceholder extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isDark;

  const FailedPlaceholder({
    super.key,
    required this.item,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final title = item['title'] as String? ?? 'Metadata not found';
    final artist = item['artist'] as String? ?? 'Tap to edit manually';
    final errorMessage = item['errorMessage'] as String? ?? 'No album found.';

    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
          ),
          child: const Center(
            child: Icon(
              LucideIcons.alertTriangle,
              color: Colors.redAccent,
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.redAccent,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                artist,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                errorMessage,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.redAccent.withValues(alpha: 0.8),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
