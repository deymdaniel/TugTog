import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/services/supabase_service.dart';

class QueueItemCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final data = item['data'] ?? {};
    final int quantity = item['quantity'] ?? 1;
    final results = data['results'] as List?;
    final result = (results != null && results.isNotEmpty) ? results.first as Map : {};
    final fullTitle = result['title'] as String? ?? 'Unknown Release';
    final coverUrl = result['cover_image'] as String?;

    final String rawCondition = item['condition'] ?? 'No Cond';
    final String compactCondition = rawCondition.contains('(')
        ? rawCondition.split('(').last.replaceAll(')', '').trim()
        : rawCondition;
    final String rawMethod = item['grading_method'] ?? 'No Grading';
    final String compactMethod = rawMethod == 'Visual Grade Only'
        ? 'Visual'
        : (rawMethod == 'Play-Tested' ? 'Tested' : rawMethod);

    Color backgroundColor;
    Color borderColor;

    if (isSelected) {
      backgroundColor = AppColors.primary.withOpacity(0.15);
      borderColor = AppColors.primary;
    } else if (isInvalid) {
      backgroundColor = Colors.redAccent.withOpacity(0.05);
      borderColor = Colors.redAccent;
    } else {
      backgroundColor = isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03);
      borderColor = isDark ? Colors.white10 : Colors.black.withOpacity(0.05);
    }

    final cardWidget = GestureDetector(
      onTap: isSelectionMode ? onSelect : onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: EdgeInsets.all(isSelected ? 11 : 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
        ),
        child: Row(
            children: [
              // Checkbox or Delete icon
              if (isSelectionMode)
                GestureDetector(
                  onTap: onSelect,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.textSecondary,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                          : null,
                    ),
                  ),
                )
              else
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onDelete();
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: Icon(
                          LucideIcons.trash2,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

              if (item['status'] == 'loading')
                Expanded(child: ShimmerPlaceholder(isDark: isDark))
              else if (item['status'] == 'failed')
                Expanded(child: FailedPlaceholder(item: item, isDark: isDark))
              else ...[
                // Image
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: item['custom_image'] != null
                          ? Image.file(
                              File(item['custom_image']),
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            )
                          : (coverUrl != null
                              ? Image.network(
                                  coverUrl,
                                  headers: SupabaseService.instance.authHeaders,
                                  width: 50,
                                  height: 50,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 50,
                                    height: 50,
                                    color: Colors.grey,
                                  ),
                                )
                              : Container(
                                  width: 50,
                                  height: 50,
                                  color: Colors.grey,
                                )),
                    ),
                    Positioned.fill(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onPhotoTapped,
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
                  ],
                ),
                const SizedBox(width: 16),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              fullTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (quantity > 1) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                'Qty: $quantity',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          // Media Type Badge
                          if (item['media_type'] != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: isDark ? Colors.white24 : Colors.black12,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item['media_type'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white70 : Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          
                          if (item['media_type'] != null)
                            Container(
                              width: 3,
                              height: 3,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.textSecondary,
                              ),
                            ),

                          // Price Chip (Inline Editable)
                          GestureDetector(
                            onTap: onPriceTapped,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: item['price'] != null
                                    ? AppColors.primary.withOpacity(0.15)
                                    : Colors.redAccent.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: item['price'] != null
                                      ? (isDark ? Colors.white24 : Colors.black12)
                                      : Colors.redAccent.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item['price'] != null ? '\$${item['price']}' : 'No Price',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: item['price'] != null
                                          ? (isDark ? Colors.white70 : Colors.black87)
                                          : Colors.redAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 10,
                                    color: item['price'] != null
                                        ? (isDark ? Colors.white70 : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.textSecondary,
                            ),
                          ),

                          // Condition Chip (Inline Editable)
                          GestureDetector(
                            onTap: onConditionTapped,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: item['condition'] != null
                                    ? AppColors.primary.withOpacity(0.15)
                                    : Colors.redAccent.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: item['condition'] != null
                                      ? (isDark ? Colors.white24 : Colors.black12)
                                      : Colors.redAccent.withOpacity(0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item['condition'] != null ? compactCondition : 'No Cond',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: item['condition'] != null
                                          ? (isDark ? Colors.white70 : Colors.black87)
                                          : Colors.redAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 10,
                                    color: item['condition'] != null
                                        ? (isDark ? Colors.white70 : Colors.black87)
                                        : Colors.redAccent,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          if (item['grading_method'] != null) ...[
                            Container(
                              width: 3,
                              height: 3,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              compactMethod,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),

                if (!isSelectionMode)
                   Row(
                     mainAxisSize: MainAxisSize.min,
                     children: [
                       if (isPro && quantity > 1 && onSplit != null) ...[
                         GestureDetector(
                           onTap: () {
                             HapticFeedback.lightImpact();
                             onSplit!();
                           },
                           behavior: HitTestBehavior.opaque,
                           child: Container(
                             padding: const EdgeInsets.all(6),
                             margin: const EdgeInsets.only(right: 8),
                             decoration: BoxDecoration(
                               color: isDark
                                   ? Colors.white.withValues(alpha: 0.05)
                                   : Colors.black.withValues(alpha: 0.03),
                               shape: BoxShape.circle,
                               border: Border.all(
                                 color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.05),
                                 width: 1,
                               ),
                             ),
                             child: const Icon(
                               LucideIcons.scissors,
                               size: 14,
                               color: AppColors.textSecondary,
                             ),
                           ),
                         ),
                       ],
                       const Icon(
                         LucideIcons.chevronRight,
                         size: 20,
                         color: AppColors.textSecondary,
                       ),
                     ],
                   ),
              ],
            ],
          ),
        ),
      ),
    );

    if (isSelectionMode) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: cardWidget,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: Key(item['id']?.toString() ?? UniqueKey().toString()),
        direction: DismissDirection.endToStart,
        background: Container(
          padding: const EdgeInsets.only(right: 24),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            LucideIcons.trash2,
            color: Colors.white,
            size: 24,
          ),
        ),
        onDismissed: (_) {
          HapticFeedback.mediumImpact();
          onDelete();
        },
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
