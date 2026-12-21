// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';

class _FavoriteHeartIcon extends StatefulWidget {
  const _FavoriteHeartIcon({required this.isFavorited});

  final bool isFavorited;

  @override
  State<_FavoriteHeartIcon> createState() => _FavoriteHeartIconState();
}

class _FavoriteHeartIconState extends State<_FavoriteHeartIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.fast,
      value: 1.0,
    );
    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: AppMotion.easeOut),
    );
  }

  @override
  void didUpdateWidget(covariant _FavoriteHeartIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isFavorited &&
        widget.isFavorited &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Icon(
        widget.isFavorited ? Icons.favorite : Icons.favorite_border,
        color: widget.isFavorited ? Colors.redAccent : Colors.white,
        size: 14,
      ),
    );
  }
}

class ListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final String heroTag;
  final bool isFavorited;
  final int favoriteCount;
  final VoidCallback onTap;
  final VoidCallback onFavoriteTap;

  const ListingCard({
    super.key,
    required this.listing,
    required this.heroTag,
    required this.isFavorited,
    required this.favoriteCount,
    required this.onTap,
    required this.onFavoriteTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSold = listing['is_sold'] as bool? ?? false;

    final String? lockedUntilStr = listing['locked_until'] as String?;
    final bool isReserved =
        !isSold &&
        lockedUntilStr != null &&
        DateTime.parse(lockedUntilStr).toLocal().isAfter(DateTime.now());

    final double price = (listing['price_cents'] as int) / 100;
    final imageList = listing['image_urls'] as List?;
    String? rawCoverUrl;
    if (imageList != null &&
        imageList.isNotEmpty &&
        imageList.first.toString().trim().isNotEmpty) {
      rawCoverUrl = imageList.first.toString();
    } else {
      rawCoverUrl = listing['cover_art_url'] as String?;
    }
    final coverUrl = (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty)
        ? SupabaseService.instance.getImageUrl(rawCoverUrl)
        : null;

    final title = (listing['title'] as String?).orPlaceholder();
    final artist = (listing['artist'] as String?).orPlaceholder();
    final mediaType = (listing['media_type'] as String?).orPlaceholder('CD');

    String grade = (listing['condition_grade'] as String?).orPlaceholder('VG+');
    if (grade.contains('(') && grade.contains(')')) {
      grade = grade.split('(').last.replaceAll(')', '').trim();
    }

    final profiles = listing['profiles'] as Map?;
    final sellerName = (profiles?['username'] as String?).orPlaceholder(
      'seller',
    );

    final Map<String, String> imageHeaders =
        SupabaseService.instance.authHeaders;
    final formattedPrice = price.humanizedCurrency('PHP');

    return Semantics(
      label: '$title by $artist, $formattedPrice, condition $grade',
      child: InteractiveCard(
        onTap: onTap,
        scaleDownTo: isSold ? 1.0 : 0.96,
        child: Opacity(
          opacity: isSold ? 0.75 : 1.0,
          child: Card(
            elevation: 0,
            color: isDark ? AppColors.darkSurface : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      coverUrl != null
                          ? Hero(
                              tag: heroTag,
                              child: ImageFade(
                                image: ResizeImage(
                                  CachedNetworkImageProvider(
                                    coverUrl,
                                    headers: imageHeaders,
                                  ),
                                  width: 350,
                                  height: 350,
                                ),
                                fit: BoxFit.cover,
                                placeholder: Container(
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.grey.shade100,
                                ),
                                errorBuilder: (context, exception) => Container(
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
                              ),
                            )
                          : Container(
                              color: isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.04),
                              alignment: Alignment.center,
                              child: SvgPicture.asset(
                                mediaType == 'Vinyl'
                                    ? 'assets/svg/vinyl.svg'
                                    : 'assets/svg/cd.svg',
                                width: 48,
                                height: 48,
                                colorFilter: ColorFilter.mode(
                                  isDark ? Colors.white30 : Colors.black26,
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),

                      if (isSold)
                        Container(
                          color: Colors.black.withValues(alpha: 0.5),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'SOLD',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ),
                        )
                      else if (isReserved)
                        Container(
                          color: Colors.black.withValues(alpha: 0.3),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.white24,
                                  width: 0.5,
                                ),
                              ),
                              child: const Text(
                                'RESERVED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ),

                      Positioned(
                        top: 8,
                        right: 8,
                        child: Semantics(
                          button: true,
                          label: isFavorited
                              ? 'Remove from likes'
                              : 'Add to likes',
                          child: InteractiveCard(
                            scaleDownTo: 0.85,
                            onTap: isSold ? () {} : onFavoriteTap,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              child: Align(
                                alignment: Alignment.topRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white24,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _FavoriteHeartIcon(
                                        isFavorited: isFavorited,
                                      ),
                                      if (favoriteCount > 0) ...[
                                        const SizedBox(width: 4),
                                        Text(
                                          '$favoriteCount',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: _buildMicroBadge(mediaType, isDark, solid: true),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(10.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildMicroBadge(grade, isDark, primary: true),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _formatListingAge(
                                listing['created_at'] as String?,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formattedPrice,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.primary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '@$sellerName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMicroBadge(
    String text,
    bool isDark, {
    bool primary = false,
    Color? color,
    bool solid = false,
  }) {
    Color bgColor = primary
        ? (isDark
              ? AppColors.darkPrimary.withValues(alpha: 0.15)
              : AppColors.primary.withValues(alpha: 0.1))
        : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05));
    Color textColor =
        color ??
        (primary
            ? (isDark ? AppColors.darkPrimary : AppColors.primary)
            : (isDark ? Colors.grey.shade300 : Colors.grey.shade800));

    if (solid) {
      bgColor = isDark
          ? Colors.black.withValues(alpha: 0.7)
          : Colors.black.withValues(alpha: 0.85);
      textColor = Colors.white;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: (primary && !solid)
            ? Border.all(color: textColor.withValues(alpha: 0.5), width: 0.5)
            : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          height: 1.1,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  String _formatListingAge(String? createdAtStr) {
    if (createdAtStr == null) return 'Recently';
    try {
      final createdAt = DateTime.parse(createdAtStr).toLocal();
      final difference = DateTime.now().difference(createdAt);
      if (difference.inDays >= 365) {
        final years = (difference.inDays / 365).floor();
        return '${years}y ago';
      } else if (difference.inDays >= 30) {
        final months = (difference.inDays / 30).floor();
        return '${months}mo ago';
      } else if (difference.inDays >= 1) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours >= 1) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes >= 1) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (_) {
      return 'Recently';
    }
  }
}

class ListingSkeletonCard extends StatelessWidget {
  const ListingSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      elevation: 0,
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: Container(color: Colors.white)),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 16,
                  width: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 12,
                  width: 80,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
