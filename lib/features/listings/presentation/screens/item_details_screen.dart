import 'dart:ui';
import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tugtog/core/extensions/string_extensions.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_fade/image_fade.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/app_snackbar.dart';
import 'package:tugtog/shared/widgets/interactive_card.dart';
import 'package:tugtog/shared/widgets/edgy.dart';
import 'package:tugtog/features/listings/presentation/screens/listing_form_screen.dart';

class ItemDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> listing;
  final String? heroTag;

  const ItemDetailsScreen({super.key, required this.listing, this.heroTag});

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  late Map<String, dynamic> _listingData;
  StreamSubscription<List<Map<String, dynamic>>>? _listingSubscription;
  StreamSubscription<Map<String, dynamic>>? _listingUpdatesSubscription;

  bool _isFavorited = false;
  bool _isLoadingFav = false;

  double _averageRating = 0.0;
  int _totalReviews = 0;
  bool _isLoadingSeller = true;
  int _currentImageIndex = 0;
  final List<String> _carouselImages = [];

  bool _isFollowingSeller = false;
  bool _isSelfSeller = false;

  @override
  void initState() {
    super.initState();
    _listingData = Map<String, dynamic>.from(widget.listing);
    _setupRealtimeSubscription();
    _setupListingUpdatesSubscription();

    _checkIfFavorited();
    _checkFollowState();

    final rawCoverUrl = _listingData['cover_art_url'] as String?;
    final coverUrl = rawCoverUrl != null
        ? SupabaseService.instance.getImageUrl(rawCoverUrl)
        : null;
    final extraImages = List<String>.from(
      (_listingData['image_urls'] as Iterable<Object?>?) ?? const [],
    );
    if (extraImages.isNotEmpty) {
      _carouselImages.addAll(extraImages.where((url) => url.isNotEmpty));
    } else if (coverUrl != null && coverUrl.isNotEmpty) {
      _carouselImages.add(coverUrl);
    }

    _fetchSellerRating();
    _fetchSellerProfile();
  }

  void _setupRealtimeSubscription() {
    _listingSubscription = SupabaseService.instance.client
        .from('listings')
        .stream(primaryKey: ['id'])
        .eq('id', _listingData['id'] as Object)
        .listen((List<Map<String, dynamic>> data) {
          if (data.isNotEmpty && mounted) {
            setState(() {
              final newData = data.first;
              // Keep profiles data intact if it exists in the original listing map
              if (_listingData['profiles'] != null &&
                  newData['profiles'] == null) {
                newData['profiles'] = _listingData['profiles'];
              }
              _listingData.addAll(newData);
            });
          }
        });
  }

  @override
  void dispose() {
    _listingSubscription?.cancel();
    _listingUpdatesSubscription?.cancel();
    super.dispose();
  }

  void _setupListingUpdatesSubscription() {
    _listingUpdatesSubscription = SupabaseService.instance.listingUpdates
        .listen((update) {
          if (!mounted) return;
          final listingId = update['id'] as String?;
          if (listingId == null || listingId != _listingData['id']) return;

          setState(() {
            update.forEach((key, value) {
              if (key != 'id' && key != 'is_favorited') {
                _listingData[key] = value;
              }
            });
            if (update.containsKey('is_favorited')) {
              final isFavorited = update['is_favorited'] as bool;
              if (_isFavorited != isFavorited) {
                _isFavorited = isFavorited;
              }
            }
          });
        });
  }

  Future<void> _checkFollowState() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    final sellerId = _listingData['seller_id'];
    if (user == null || sellerId == null) return;

    if (user.id == sellerId) {
      if (mounted) {
        setState(() {
          _isSelfSeller = true;
        });
      }
      return;
    }

    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('follows')
          .select('id')
          .eq('follower_id', user.id)
          .eq('following_id', sellerId as Object)
          .maybeSingle();
      if (mounted) {
        setState(() {
          _isFollowingSeller = response != null;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleFollowSeller() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    final sellerId = _listingData['seller_id'];
    if (user == null || sellerId == null || _isSelfSeller) {
      if (user == null && mounted) {
        AuthBottomSheet.show(
          context,
          onSuccess: () {
            _checkFollowState();
          },
        );
      }
      return;
    }

    final wasFollowing = _isFollowingSeller;
    setState(() {
      _isFollowingSeller = !wasFollowing;
    });

    try {
      final client = SupabaseService.instance.client;
      if (wasFollowing) {
        await client
            .from('follows')
            .delete()
            .eq('follower_id', user.id)
            .eq('following_id', sellerId as Object);
      } else {
        await client.from('follows').insert({
          'follower_id': user.id,
          'following_id': sellerId,
        });
      }
    } catch (e) {
      if (!wasFollowing &&
          (e.toString().contains('23505') ||
              e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _isFollowingSeller = true;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _isFollowingSeller = wasFollowing;
        });
        AppSnackBar.show(
          context,
          message: 'Failed to update follow: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _fetchSellerRating() async {
    final sellerId = _listingData['seller_id'];
    if (sellerId == null) {
      if (mounted) setState(() => _isLoadingSeller = false);
      return;
    }

    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('reviews')
          .select('rating')
          .eq('reviewee_id', sellerId as Object);

      if ((response as List).isNotEmpty) {
        final reviews = response as List;
        double sum = 0;
        for (var r in reviews) {
          sum += (r['rating'] as num).toDouble();
        }
        if (mounted) {
          setState(() {
            _totalReviews = reviews.length;
            _averageRating = sum / reviews.length;
            _isLoadingSeller = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingSeller = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSeller = false);
    }
  }

  Future<void> _checkIfFavorited() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() => _isLoadingFav = true);
    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('favorites')
          .select('id')
          .eq('user_id', user.id)
          .eq('listing_id', _listingData['id'] as Object)
          .maybeSingle();

      if (mounted) {
        setState(() {
          _isFavorited = response != null;
          _isLoadingFav = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingFav = false);
    }
  }

  Future<void> _toggleFavorite() async {
    final isSold = _listingData['is_sold'] as bool? ?? false;
    if (isSold) {
      AppSnackBar.show(
        context,
        message: 'Cannot favorite a sold item.',
        isError: true,
      );
      return;
    }

    if (_isSelfSeller) {
      AppSnackBar.show(
        context,
        message: 'Cannot favorite your own listing.',
        isError: true,
      );
      return;
    }

    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _checkIfFavorited();
        },
      );
      return;
    }

    final client = SupabaseService.instance.client;
    final nextState = !_isFavorited;

    setState(() => _isFavorited = nextState);

    SupabaseService.instance.notifyListingUpdated({
      'id': _listingData['id'],
      'is_favorited': nextState,
    });

    try {
      if (nextState) {
        await client.from('favorites').insert({
          'user_id': user.id,
          'listing_id': _listingData['id'],
        });
      } else {
        await client
            .from('favorites')
            .delete()
            .eq('user_id', user.id)
            .eq('listing_id', _listingData['id'] as Object);
      }
    } catch (e) {
      if (nextState &&
          (e.toString().contains('23505') ||
              e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() => _isFavorited = true);
        }
        SupabaseService.instance.notifyListingUpdated({
          'id': _listingData['id'],
          'is_favorited': true,
        });
        return;
      }
      if (mounted) {
        setState(() => _isFavorited = !nextState);
        AppSnackBar.show(
          context,
          message: 'Failed to update favorite: $e',
          isError: true,
        );
      }
      SupabaseService.instance.notifyListingUpdated({
        'id': _listingData['id'],
        'is_favorited': !nextState,
      });
    }
  }

  Future<void> _joinWaitlist() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(context, isSignUp: true, onSuccess: _joinWaitlist);
      return;
    }

    try {
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      await SupabaseService.instance.client.from('listing_waitlists').insert({
        'listing_id': widget.listing['id'],
        'user_id': user.id,
      });

      if (mounted) {
        Navigator.pop(context);
        AppSnackBar.show(
          context,
          message:
              'Added to waitlist! We will notify you if this item becomes available.',
          isError: false,
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        final errStr = e.toString();
        if (errStr.contains('unique constraint') ||
            errStr.contains('duplicate key')) {
          AppSnackBar.show(
            context,
            message: 'You are already on the waitlist for this item.',
            isError: false,
          );
        } else {
          AppSnackBar.show(
            context,
            message: 'Failed to join waitlist: $e',
            isError: true,
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final isSold = _listingData['is_sold'] as bool? ?? false;

    final String? lockedUntilStr = _listingData['locked_until'] as String?;
    final bool isReserved =
        !isSold &&
        lockedUntilStr != null &&
        DateTime.parse(lockedUntilStr).toLocal().isAfter(DateTime.now());

    final double price = (_listingData['price_cents'] as int) / 100;
    final title = (_listingData['title'] as String?).orPlaceholder(
      'Unknown Title',
    );
    final artist = (_listingData['artist'] as String?).orPlaceholder(
      'Unknown Artist',
    );
    final mediaType = (_listingData['media_type'] as String?).orPlaceholder(
      'CD',
    );
    final grade = (_listingData['condition_grade'] as String?).orPlaceholder(
      'VG+',
    );
    final method = (_listingData['grading_method'] as String?).orPlaceholder(
      'Visual Grade Only',
    );
    final genres = List<String>.from(
      (_listingData['genre'] as Iterable<Object?>?) ?? const [],
    );
    final year = _listingData['release_year'] as int?;

    // Inactivity warning calculations
    final lastSeenStr = _listingData['profiles']?['last_seen_at'] as String?;
    bool isHighlyInactiveSeller = false;
    bool isInactiveSeller = false;
    int inactiveDays = 0;
    if (lastSeenStr != null) {
      final lastSeen = DateTime.parse(lastSeenStr).toLocal();
      inactiveDays = DateTime.now().difference(lastSeen).inDays;
      if (inactiveDays >= 30) {
        isHighlyInactiveSeller = true;
      } else if (inactiveDays >= 14) {
        isInactiveSeller = true;
      }
    }

    // Discogs token/headers setup for authenticated network images
    final Map<String, String> imageHeaders =
        SupabaseService.instance.authHeaders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('LISTING DETAILS'),
        actions: [
          _isLoadingFav
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : Semantics(
                  button: true,
                  label: _isFavorited ? 'Remove from likes' : 'Add to likes',
                  child: IconButton(
                    tooltip: _isFavorited
                        ? 'Remove from likes'
                        : 'Add to likes',
                    icon: Icon(
                      _isFavorited ? Icons.favorite : Icons.favorite_border,
                      color: _isFavorited ? Colors.redAccent : null,
                    ),
                    onPressed: (isSold || _isSelfSeller)
                        ? null
                        : _toggleFavorite,
                  ),
                ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isHighlyInactiveSeller && !_isSelfSeller)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(
                              alpha: isDark ? 0.15 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                LucideIcons.alertTriangle,
                                color: Colors.red,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Inactive Seller Warning',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                        color: Colors.red,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'This seller has been inactive for $inactiveDays days. Direct checkout is disabled. Please contact the seller via chat to verify if the item is still available.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (isInactiveSeller && !_isSelfSeller)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(
                              alpha: isDark ? 0.15 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.amber.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                LucideIcons.alertCircle,
                                color: Colors.amber,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Seller Unresponsive Notice',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                        color: Colors.amber,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'This seller has not been active recently (last seen $inactiveDays days ago). We strongly recommend messaging them first before checking out to confirm the item is still available.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Hero Image Carousel
                      Hero(
                        tag: widget.heroTag ?? 'cover_${_listingData['id']}',
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 30,
                                offset: const Offset(0, 15),
                              ),
                            ],
                          ),
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white10
                                    : Colors.black.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  width: 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _carouselImages.isEmpty
                                  ? SvgPicture.asset(
                                      mediaType == 'Vinyl'
                                          ? 'assets/svg/vinyl.svg'
                                          : 'assets/svg/cd.svg',
                                      width: 90,
                                      height: 90,
                                      colorFilter: ColorFilter.mode(
                                        isDark
                                            ? Colors.white30
                                            : Colors.black26,
                                        BlendMode.srcIn,
                                      ),
                                    )
                                  : Stack(
                                      children: [
                                        PageView.builder(
                                          itemCount: _carouselImages.length,
                                          onPageChanged: (idx) {
                                            setState(
                                              () => _currentImageIndex = idx,
                                            );
                                          },
                                          itemBuilder: (context, index) {
                                            return ImageFade(
                                              image: CachedNetworkImageProvider(
                                                _carouselImages[index],
                                                headers: imageHeaders,
                                              ),
                                              fit: BoxFit.cover,
                                              placeholder: Container(
                                                color: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade100,
                                              ),
                                              errorBuilder:
                                                  (context, exception) =>
                                                      Container(
                                                        color: isDark
                                                            ? Colors.white10
                                                            : Colors
                                                                  .grey
                                                                  .shade100,
                                                        alignment:
                                                            Alignment.center,
                                                        child: SvgPicture.asset(
                                                          mediaType == 'Vinyl'
                                                              ? 'assets/svg/vinyl.svg'
                                                              : 'assets/svg/cd.svg',
                                                          width: 90,
                                                          height: 90,
                                                          colorFilter:
                                                              ColorFilter.mode(
                                                                isDark
                                                                    ? Colors
                                                                          .white30
                                                                    : Colors
                                                                          .black26,
                                                                BlendMode.srcIn,
                                                              ),
                                                        ),
                                                      ),
                                            );
                                          },
                                        ),
                                        if (_carouselImages.length > 1)
                                          Positioned(
                                            bottom: 12,
                                            left: 0,
                                            right: 0,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: List.generate(
                                                _carouselImages.length,
                                                (index) => Container(
                                                  margin:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                      ),
                                                  width: 8,
                                                  height: 8,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color:
                                                        _currentImageIndex ==
                                                            index
                                                        ? (isDark
                                                              ? AppColors
                                                                    .darkPrimary
                                                              : AppColors
                                                                    .primary)
                                                        : Colors.white
                                                              .withValues(
                                                                alpha: 0.5,
                                                              ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.2,
                                                            ),
                                                        blurRadius: 2,
                                                        offset: const Offset(
                                                          0,
                                                          1,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Title & Artist
                      Text(
                        title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        artist,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkSecondary
                              : AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                          ],
                        ),
                      ),

                      // Metadata Chips
                      Edgy(
                        axis: Axis.horizontal,
                        fadeStart: false,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: Row(
                            children: [
                              _buildMetadataChip(
                                mediaType,
                                isDark,
                                primary: true,
                              ),
                              if (year != null) ...[
                                const SizedBox(width: 8),
                                _buildMetadataChip('Year: $year', isDark),
                              ],
                              ...genres.map(
                                (g) => Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _buildMetadataChip(g, isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_listingData['created_at'] != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _formatUploadedDate(
                                _listingData['created_at'] as String?,
                                Localizations.localeOf(context).languageCode,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Condition Grading
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.award,
                                size: 18,
                                color: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'GOLDMINE CONDITION',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(
                                LucideIcons.checkCircle,
                                color: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Grade: $grade',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Method: $method',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Seller Notes
                      if ((_listingData['notes']?.toString()).isUsable) ...[
                        const Text(
                          'SELLER NOTES',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          (_listingData['notes']?.toString()).orPlaceholder(),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Seller Profile Card
                      const Text(
                        'MEET THE SELLER',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      InteractiveCard(
                        onTap: () async {
                          final sellerId = _listingData['seller_id'] as String?;
                          if (sellerId != null) {
                            await Navigator.pushNamed<void>(
                              context,
                              AppRoutes.profile,
                              arguments: ProfileRouteArgs(userId: sellerId),
                            );
                            _checkIfFavorited();
                            _checkFollowState();
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.03)
                                : Colors.black.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? Colors.white10 : Colors.black12,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              children: [
                                ClipOval(
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    color: isDark
                                        ? Colors.white12
                                        : Colors.black12,
                                    child:
                                        _listingData['profiles']?['avatar_url'] !=
                                            null
                                        ? ImageFade(
                                            image: CachedNetworkImageProvider(
                                              _listingData['profiles']['avatar_url']
                                                  as String,
                                            ),
                                            width: 64,
                                            height: 64,
                                            fit: BoxFit.cover,
                                            placeholder: Container(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.grey.shade100,
                                            ),
                                            errorBuilder:
                                                (context, exception) =>
                                                    Container(
                                                      color: isDark
                                                          ? Colors.white10
                                                          : Colors
                                                                .grey
                                                                .shade100,
                                                      child: Center(
                                                        child: Icon(
                                                          Icons.error_outline,
                                                          size: 20,
                                                          color: isDark
                                                              ? Colors.white30
                                                              : Colors
                                                                    .grey
                                                                    .shade400,
                                                        ),
                                                      ),
                                                    ),
                                          )
                                        : const Icon(
                                            LucideIcons.user,
                                            size: 32,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '@${(_listingData['profiles']?['username']?.toString()).orPlaceholder('unknown')}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 18,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      _isLoadingSeller
                                          ? const SizedBox(
                                              height: 14,
                                              width: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Row(
                                              children: [
                                                ...List.generate(5, (index) {
                                                  if (index <
                                                      _averageRating.floor()) {
                                                    return const Icon(
                                                      Icons.star,
                                                      color: Colors.amber,
                                                      size: 16,
                                                    );
                                                  } else if (index <
                                                          _averageRating
                                                              .ceil() &&
                                                      _averageRating % 1 != 0) {
                                                    return const Icon(
                                                      Icons.star_half,
                                                      color: Colors.amber,
                                                      size: 16,
                                                    );
                                                  } else {
                                                    return Icon(
                                                      Icons.star_border,
                                                      color:
                                                          Colors.grey.shade400,
                                                      size: 16,
                                                    );
                                                  }
                                                }),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '(${_totalReviews.humanizedCount()})',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: isDark
                                                        ? AppColors
                                                              .darkTextSecondary
                                                        : AppColors
                                                              .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ],
                                  ),
                                ),
                                if (!_isSelfSeller)
                                  BouncingButton(
                                    onPressed: _toggleFollowSeller,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                    borderRadius: 100,
                                    backgroundColor: _isFollowingSeller
                                        ? (isDark
                                              ? Colors.white10
                                              : Colors.black12)
                                        : (isDark
                                              ? AppColors.darkPrimary
                                              : AppColors.primary),
                                    foregroundColor: _isFollowingSeller
                                        ? (isDark
                                              ? Colors.white70
                                              : Colors.black87)
                                        : Colors.white,
                                    child: Text(
                                      _isFollowingSeller
                                          ? 'Following'
                                          : 'Follow',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Discogs Attribution
                      Center(
                        child: GestureDetector(
                          onTap: () async {
                            final url = Uri.parse('https://www.discogs.com');
                            if (await canLaunchUrl(url)) {
                              await launchUrl(
                                url,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          child: RichText(
                            text: TextSpan(
                              text: 'Data provided by ',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                              children: const [
                                TextSpan(
                                  text: 'Discogs',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Sticky Bottom Bar
          _buildStickyBottomBar(
            context: context,
            isDark: isDark,
            highContrast: highContrast,
            price: price,
            isSold: isSold,
            isReserved: isReserved,
            isHighlyInactiveSeller: isHighlyInactiveSeller,
            isInactiveSeller: isInactiveSeller,
            inactiveDays: inactiveDays,
          ),
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar({
    required BuildContext context,
    required bool isDark,
    required bool highContrast,
    required double price,
    required bool isSold,
    required bool isReserved,
    required bool isHighlyInactiveSeller,
    required bool isInactiveSeller,
    required int inactiveDays,
  }) {
    final ctaLabel = isSold
        ? 'Sold out'
        : isReserved && !_isSelfSeller
        ? 'Join waitlist'
        : isHighlyInactiveSeller && !_isSelfSeller
        ? 'Inactive seller'
        : (_isSelfSeller ? 'Edit listing' : 'Buy now');

    final barContainer = Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      decoration: BoxDecoration(
        color: highContrast
            ? (isDark ? AppColors.darkSurface : Colors.white)
            : (isDark ? AppColors.darkSurface : Colors.white).withValues(
                alpha: 0.85,
              ),
        border: Border(
          top: BorderSide(
            color: highContrast
                ? (isDark ? Colors.white38 : Colors.black38)
                : (isDark ? Colors.white10 : Colors.black12),
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'TOTAL PRICE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    price.humanizedCurrency('PHP'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Semantics(
                  button: true,
                  label: ctaLabel,
                  child: BouncingButton(
                    onPressed:
                        isSold || (isHighlyInactiveSeller && !_isSelfSeller)
                        ? null
                        : isReserved && !_isSelfSeller
                        ? _joinWaitlist
                        : () async {
                            if (_isSelfSeller) {
                              final result =
                                  await Navigator.push<Map<String, dynamic>>(
                                    context,
                                    MaterialPageRoute<Map<String, dynamic>>(
                                      builder: (context) => ListingFormScreen(
                                        barcode:
                                            _listingData['barcode']
                                                as String? ??
                                            '',
                                        discogsData: const <dynamic, dynamic>{},
                                        initialPrice:
                                            ((_listingData['price_cents']
                                                            as int? ??
                                                        0) /
                                                    100)
                                                .toStringAsFixed(0),
                                        initialCondition:
                                            _listingData['condition_grade']
                                                as String?,
                                        initialGradingMethod:
                                            _listingData['grading_method']
                                                as String?,
                                        initialDoesSkip:
                                            _listingData['does_skip'] as bool?,
                                        initialNotes:
                                            _listingData['notes'] as String?,
                                        initialGenres:
                                            _listingData['genre'] != null
                                            ? List<String>.from(
                                                _listingData['genre']
                                                    as Iterable<Object?>,
                                              )
                                            : null,
                                        initialTitle:
                                            _listingData['title'] as String?,
                                        initialArtist:
                                            _listingData['artist'] as String?,
                                        initialCustomImages:
                                            _listingData['image_urls'] != null
                                            ? List<String>.from(
                                                _listingData['image_urls']
                                                    as Iterable<Object?>,
                                              )
                                            : null,
                                      ),
                                    ),
                                  );

                              if (!mounted) return;
                              if (result != null) {
                                if (!context.mounted) return;
                                showDialog<void>(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (context) => const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );

                                try {
                                  await SupabaseService.instance.updateListing(
                                    _listingData['id'] as String,
                                    result,
                                    _listingData['image_urls'] != null
                                        ? List<String>.from(
                                            _listingData['image_urls']
                                                as Iterable<Object?>,
                                          )
                                        : null,
                                  );
                                  if (!context.mounted) return;
                                  Navigator.pop(context);
                                  HapticsHelper.success();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Listing updated successfully',
                                      ),
                                    ),
                                  );
                                  setState(() {
                                    _listingData['price_cents'] =
                                        (double.parse(
                                                  result['price'].toString(),
                                                ) *
                                                100)
                                            .toInt();
                                    _listingData['condition_grade'] =
                                        result['condition'];
                                    _listingData['grading_method'] =
                                        result['grading_method'];
                                    _listingData['does_skip'] =
                                        result['does_skip'];
                                    _listingData['notes'] = result['notes'];
                                    _listingData['title'] = result['title'];
                                    _listingData['artist'] = result['artist'];
                                    _listingData['media_type'] =
                                        result['media_type'];
                                    if (result['genres'] != null) {
                                      _listingData['genre'] = SupabaseService
                                          .instance
                                          .normalizeGenres(
                                            List<dynamic>.from(
                                              result['genres']
                                                  as Iterable<Object?>,
                                            ),
                                          );
                                    }
                                  });
                                } catch (e) {
                                  if (!context.mounted) return;
                                  Navigator.pop(context);
                                  HapticsHelper.error();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to update: $e'),
                                    ),
                                  );
                                }
                              }
                              return;
                            }

                            final user = SupabaseService
                                .instance
                                .client
                                .auth
                                .currentUser;

                            void navigateToCheckout() {
                              Navigator.pushNamed<void>(
                                context,
                                AppRoutes.checkout,
                                arguments: CheckoutRouteArgs(
                                  listing: _listingData,
                                ),
                              );
                            }

                            // Prompt warning dialog for 14-29 days inactive sellers
                            if (isInactiveSeller) {
                              final proceed = await showDialog<bool>(
                                context: context,
                                builder: (context) {
                                  final dialogHighContrast =
                                      MediaQuery.highContrastOf(context);
                                  final dialogCard = Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: dialogHighContrast
                                          ? (isDark
                                                ? AppColors.darkSurface
                                                : Colors.white)
                                          : (isDark
                                                ? AppColors.darkSurface
                                                      .withValues(alpha: 0.85)
                                                : Colors.white.withValues(
                                                    alpha: 0.9,
                                                  )),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: dialogHighContrast
                                            ? (isDark
                                                  ? Colors.white38
                                                  : Colors.black38)
                                            : (isDark
                                                  ? Colors.white10
                                                  : Colors.black.withValues(
                                                      alpha: 0.05,
                                                    )),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.withValues(
                                                  alpha: 0.15,
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                LucideIcons.alertTriangle,
                                                color: Colors.amber,
                                                size: 24,
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: Text(
                                                'Seller Unresponsive',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 18,
                                                  color: isDark
                                                      ? Colors.white
                                                      : Colors.black87,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'This seller has not been active recently (last seen $inactiveDays days ago).\n\nIf they do not ship within 72 hours of payment, your order will be cancelled and refunded automatically. We recommend messaging them first.',
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.5,
                                            color: isDark
                                                ? Colors.white70
                                                : Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 12,
                                                    ),
                                                foregroundColor: isDark
                                                    ? Colors.white70
                                                    : Colors.black87,
                                              ),
                                              child: const Text(
                                                'Message Seller',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            ElevatedButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: isDark
                                                    ? AppColors.darkPrimary
                                                    : AppColors.primary,
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 12,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                elevation: 0,
                                              ),
                                              child: const Text(
                                                'Buy Anyway',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );

                                  return Dialog(
                                    backgroundColor: Colors.transparent,
                                    insetPadding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 24,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: dialogHighContrast
                                          ? dialogCard
                                          : BackdropFilter(
                                              filter: ImageFilter.blur(
                                                sigmaX: 10,
                                                sigmaY: 10,
                                              ),
                                              child: dialogCard,
                                            ),
                                    ),
                                  );
                                },
                              );
                              if (proceed == false) {
                                // Open Chat Room
                                final sellerId =
                                    _listingData['seller_id'] as String?;
                                final listingId = _listingData['id'] as String?;
                                if (sellerId != null &&
                                    listingId != null &&
                                    context.mounted) {
                                  await Navigator.pushNamed<void>(
                                    context,
                                    AppRoutes.openListingChat,
                                    arguments: OpenListingChatRouteArgs(
                                      listingId: listingId,
                                      sellerId: sellerId,
                                    ),
                                  );
                                }
                                return;
                              } else if (proceed != true) {
                                return; // User cancelled or dismissed the dialog
                              }
                            }

                            if (!context.mounted) return;
                            if (user == null) {
                              AuthBottomSheet.show(
                                context,
                                isSignUp: true,
                                onSuccess: navigateToCheckout,
                              );
                              return;
                            }

                            navigateToCheckout();
                          },
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    borderRadius: 100,
                    backgroundColor:
                        isSold || (isHighlyInactiveSeller && !_isSelfSeller)
                        ? (isDark ? Colors.white10 : Colors.black12)
                        : isReserved && !_isSelfSeller
                        ? (isDark
                              ? const Color(0xFF3F3F46)
                              : const Color(0xFFE4E4E7))
                        : (isDark ? AppColors.darkPrimary : AppColors.primary),
                    foregroundColor:
                        isSold || (isHighlyInactiveSeller && !_isSelfSeller)
                        ? (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary)
                        : isReserved && !_isSelfSeller
                        ? (isDark
                              ? const Color(0xFFC4B5FD)
                              : const Color(0xFF6D28D9))
                        : Colors.white,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isSold
                            ? 'SOLD OUT'
                            : isReserved && !_isSelfSeller
                            ? 'WAITLIST'
                            : isHighlyInactiveSeller && !_isSelfSeller
                            ? 'INACTIVE SELLER'
                            : (_isSelfSeller ? 'EDIT LISTING' : 'BUY NOW'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (!isSold && !_isSelfSeller)
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white10
                        : Colors.black.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Semantics(
                    button: true,
                    label: 'Message seller',
                    child: IconButton(
                      tooltip: 'Message seller',
                      onPressed: () async {
                        final user =
                            SupabaseService.instance.client.auth.currentUser;
                        if (user == null) {
                          AuthBottomSheet.show(context, isSignUp: true);
                          return;
                        }

                        final sellerId = _listingData['seller_id'] as String?;
                        final listingId = _listingData['id'] as String?;
                        if (sellerId == null || listingId == null) return;
                        await Navigator.pushNamed<void>(
                          context,
                          AppRoutes.openListingChat,
                          arguments: OpenListingChatRouteArgs(
                            listingId: listingId,
                            sellerId: sellerId,
                          ),
                        );
                      },
                      padding: const EdgeInsets.all(16),
                      icon: const Icon(LucideIcons.messageCircle),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return ClipRect(
      child: highContrast
          ? barContainer
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: barContainer,
            ),
    );
  }

  Widget _buildMetadataChip(String text, bool isDark, {bool primary = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: primary
            ? (isDark
                  ? AppColors.darkPrimary.withValues(alpha: 0.15)
                  : AppColors.primary.withValues(alpha: 0.1))
            : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05)),
        borderRadius: BorderRadius.circular(100),
        border: primary
            ? Border.all(
                color: isDark
                    ? AppColors.darkPrimary.withValues(alpha: 0.5)
                    : AppColors.primary.withValues(alpha: 0.5),
                width: 1,
              )
            : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: primary
              ? (isDark ? AppColors.darkPrimary : AppColors.primary)
              : null,
        ),
      ),
    );
  }

  Future<void> _fetchSellerProfile() async {
    final sellerId = _listingData['seller_id'] as String?;
    if (sellerId == null) return;
    try {
      final response = await SupabaseService.instance.client
          .from('profiles')
          .select('username, avatar_url, last_seen_at')
          .eq('id', sellerId)
          .single();

      if (mounted) {
        setState(() {
          _listingData['profiles'] = response;
        });
      }
    } catch (_) {}
  }

  String _formatUploadedDate(String? createdAtStr, String languageCode) {
    if (createdAtStr == null) return 'Unknown Date';
    final date = DateTime.tryParse(createdAtStr);
    if (date == null) return 'Unknown Date';
    return 'Listed: ${date.formattedDate(languageCode)}';
  }
}
