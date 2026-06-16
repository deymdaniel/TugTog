import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/services/supabase_service.dart';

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
  double _swipeProgress = 0.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;

    final data = widget.item['data'] ?? {};
    final int quantity = widget.item['quantity'] ?? 1;
    final results = data['results'] as List?;
    final result = (results != null && results.isNotEmpty) ? results.first as Map : {};
    
    // Parse title and artist
    final String fullTitle = result['title'] as String? ?? 'Unknown Release';
    String parsedTitle = fullTitle;
    String parsedArtist = 'Unknown Artist';
    if (fullTitle.contains(' - ')) {
      final parts = fullTitle.split(' - ');
      parsedArtist = parts.first.trim();
      parsedTitle = parts.sublist(1).join(' - ').trim();
    }
    
    final String titleText = (widget.item['title'] as String?)?.isNotEmpty == true
        ? widget.item['title']
        : parsedTitle;
    final String artistText = (widget.item['artist'] as String?)?.isNotEmpty == true
        ? widget.item['artist']
        : parsedArtist;

    final coverUrl = result['cover_image'] as String?;

    final String rawCondition = widget.item['condition'] ?? 'No Cond';
    final String compactCondition = rawCondition.contains('(')
        ? rawCondition.split('(').last.replaceAll(')', '').trim()
        : rawCondition;
    final String rawMethod = widget.item['grading_method'] ?? 'No Grading';
    final String compactMethod = rawMethod == 'Visual Grade Only'
        ? 'Visual'
        : (rawMethod == 'Play-Tested' ? 'Tested' : rawMethod);

    Color backgroundColor;
    Color borderColor;

    if (widget.isSelected) {
      backgroundColor = AppColors.primary.withOpacity(0.15);
      borderColor = AppColors.primary;
    } else if (widget.isInvalid) {
      backgroundColor = Colors.redAccent.withOpacity(0.05);
      borderColor = Colors.redAccent;
    } else {
      backgroundColor = isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03);
      borderColor = isDark ? Colors.white10 : Colors.black.withOpacity(0.05);
    }

    final cardWidget = GestureDetector(
      onTap: widget.isSelectionMode ? widget.onSelect : widget.onTap,
      onLongPress: widget.onLongPress,
      child: Container(
        padding: EdgeInsets.all(widget.isSelected ? 11 : 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: widget.isSelected ? 2 : 1),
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
                        color: widget.isSelected ? AppColors.primary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.isSelected ? AppColors.primary : AppColors.textSecondary,
                          width: 2,
                        ),
                      ),
                      child: widget.isSelected
                          ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                          : null,
                    ),
                  ),
                ),

              if (widget.item['status'] == 'loading')
                Expanded(child: ShimmerPlaceholder(isDark: isDark))
              else if (widget.item['status'] == 'failed')
                Expanded(child: FailedPlaceholder(item: widget.item, isDark: isDark))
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
                              File(widget.item['custom_image']),
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                            )
                          : (coverUrl != null
                              ? Image.network(
                                  coverUrl,
                                  headers: SupabaseService.instance.authHeaders,
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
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
                              color: Colors.black.withOpacity(0.3),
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
                            border: Border.all(color: isDark ? const Color(0xFF18181B) : Colors.white, width: 1.5),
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark ? Colors.white24 : Colors.black12,
                                ),
                              ),
                              child: Text(
                                widget.item['media_type'],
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                    widget.item['price'] != null ? '₱${widget.item['price']}' : 'No Price',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: widget.item['price'] != null
                                          ? (isDark ? Colors.white70 : Colors.black87)
                                          : Colors.redAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 10,
                                    color: widget.item['price'] != null
                                        ? (isDark ? Colors.white70 : Colors.black87)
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                    widget.item['condition'] != null ? compactCondition : 'No Cond',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: widget.item['condition'] != null
                                          ? (isDark ? Colors.white70 : Colors.black87)
                                          : Colors.redAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 10,
                                    color: widget.item['condition'] != null
                                        ? (isDark ? Colors.white70 : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          if (widget.item['grading_method'] != null)
                            Text(
                              compactMethod,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),

                          // Inline Split Chip
                          if (widget.isPro && quantity > 1 && widget.onSplit != null)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                widget.onSplit!();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                      size: 10,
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
                        ],
                      ),
                    ],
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = constraints.maxWidth;
          final cardRight = cardWidth * (1.0 - _swipeProgress);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipPath(
                  clipper: SwipeBackgroundClipper(cardRight: cardRight),
                  child: Container(
                    padding: const EdgeInsets.only(right: 24),
                    alignment: Alignment.centerRight,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.trash2,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
              Dismissible(
                key: Key(widget.item['id']?.toString() ?? UniqueKey().toString()),
                direction: DismissDirection.endToStart,
                background: const SizedBox.shrink(),
                onUpdate: (details) {
                  setState(() {
                    _swipeProgress = details.progress;
                  });
                },
                onDismissed: (_) {
                  HapticFeedback.mediumImpact();
                  widget.onDelete();
                },
                child: cardWidget,
              ),
            ],
          );
        },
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
      baseColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
      highlightColor: isDark ? Colors.white.withOpacity(0.15) : Colors.black.withOpacity(0.15),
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
            color: Colors.redAccent.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.redAccent.withOpacity(0.2),
            ),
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
                  color: Colors.redAccent.withOpacity(0.8),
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

class SwipeBackgroundClipper extends CustomClipper<Path> {
  final double cardRight;
  final double borderRadius;
  SwipeBackgroundClipper({required this.cardRight, this.borderRadius = 16.0});

  @override
  Path getClip(Size size) {
    final path = Path();
    final r = borderRadius;
    if (cardRight >= size.width) {
      return path;
    }

    path.moveTo(cardRight, r);
    path.arcToPoint(
      Offset(cardRight - r, 0),
      radius: Radius.circular(r),
      clockwise: false,
    );
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(cardRight - r, size.height);
    path.arcToPoint(
      Offset(cardRight, size.height - r),
      radius: Radius.circular(r),
      clockwise: false,
    );
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant SwipeBackgroundClipper oldClipper) =>
      oldClipper.cardRight != cardRight || oldClipper.borderRadius != borderRadius;
}
