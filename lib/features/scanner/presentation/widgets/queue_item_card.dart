import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/utils/num_extensions.dart';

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
  final bool isFirst;
  final VoidCallback onTap;

  const QueueItemCard({
    super.key,
    required this.item,
    required this.isSelected,
    required this.isSelectionMode,
    required this.isInvalid,
    required this.isPro,
    this.isFirst = false,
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

class _QueueItemCardState extends State<QueueItemCard>
    with SingleTickerProviderStateMixin {
  late final SlidableController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SlidableController(this);
    if (widget.isFirst && !widget.isSelectionMode) {
      _maybeRunPreview();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _maybeRunPreview() async {
    final box = Hive.isBoxOpen('ui_hints')
        ? Hive.box<bool>('ui_hints')
        : await Hive.openBox<bool>('ui_hints');
    if (box.get('queue_item_swipe_hint', defaultValue: false) == true) {
      return;
    }
    await box.put('queue_item_swipe_hint', true);
    await _runPreview();
  }

  Future<void> _runPreview() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await _controller.openEndActionPane(
      duration: const Duration(milliseconds: 400),
    );
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    await _controller.close(duration: const Duration(milliseconds: 300));
  }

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
    final String fullTitle = (result['title'] as String?).orPlaceholder(
      'Unknown Release',
    );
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

    final String rawCondition = (widget.item['condition'] as String?)
        .orPlaceholder('Grade');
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
          borderRadius: BorderRadius.circular(16),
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
                behavior: HitTestBehavior.opaque,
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
                              ? ImageFade(
                                  image: ResizeImage(
                                    NetworkImage(
                                      coverUrl,
                                      headers:
                                          SupabaseService.instance.authHeaders,
                                    ),
                                    width: 120,
                                    height: 120,
                                  ),
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  placeholder: Container(
                                    width: 60,
                                    height: 60,
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.grey.shade100,
                                  ),
                                  errorBuilder: (context, exception) =>
                                      Container(
                                        width: 60,
                                        height: 60,
                                        color: isDark
                                            ? Colors.white10
                                            : Colors.grey.shade100,
                                        child: Center(
                                          child: Icon(
                                            Icons.error_outline,
                                            size: 20,
                                            color: isDark
                                                ? Colors.white30
                                                : Colors.grey.shade400,
                                          ),
                                        ),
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
                            quantity.humanizedCount(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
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
                                      ? (widget.item['price'] is num
                                                ? widget.item['price'] as num
                                                : num.tryParse(
                                                        widget.item['price']
                                                            .toString(),
                                                      ) ??
                                                      0)
                                            .humanizedCurrency('PHP')
                                      : 'Price',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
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
      child: Slidable(
        controller: _controller,
        endActionPane: ActionPane(
          extentRatio: 0.2,
          motion: const DrawerMotion(),
          children: [
            SlidableAction(
              onPressed: (_) {
                HapticFeedback.mediumImpact();
                widget.onDelete();
              },
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              icon: LucideIcons.trash2,
              borderRadius: BorderRadius.circular(16),
            ),
          ],
        ),
        child: cardWidget,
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
                  fontSize: 11,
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
