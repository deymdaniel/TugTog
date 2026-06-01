import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/item_details_screen.dart';
import 'package:tugtog/widgets/interactive_card.dart';
import 'package:tugtog/widgets/empty_state_view.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen> with AutomaticKeepAliveClientMixin {
  String _selectedMediaType = 'All'; // 'All', 'CD', 'Vinyl'
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _staffPicks = [];
  Set<String> _favoritedIds = {};
  bool _isLoading = true;
  bool _isFeedsLoading = true;
  String? _errorMessage;
  bool _isPillPressed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetchListings();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _fetchFavorites() async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _favoritedIds = {});
      }
      return;
    }

    try {
      final client = SupabaseService.instance.client;
      final response = await client
          .from('favorites')
          .select('listing_id')
          .eq('user_id', user.id);
      
      if (mounted) {
        setState(() {
          _favoritedIds = List<Map<String, dynamic>>.from(response)
              .map((item) => item['listing_id'] as String)
              .toSet();
        });
      }
    } catch (_) {
      // Fail silently
    }
  }

  Future<void> _toggleFavorite(String listingId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to favorite listings.')),
      );
      return;
    }

    final isAlreadyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;

    setState(() {
      if (isAlreadyFavorited) {
        _favoritedIds.remove(listingId);
      } else {
        _favoritedIds.add(listingId);
      }
    });

    try {
      if (isAlreadyFavorited) {
        await client
            .from('favorites')
            .delete()
            .eq('user_id', user.id)
            .eq('listing_id', listingId);
      } else {
        await client.from('favorites').insert({
          'user_id': user.id,
          'listing_id': listingId,
        });
      }
    } catch (e) {
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
        } else {
          _favoritedIds.remove(listingId);
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update favorite: $e')),
        );
      }
    }
  }

  Future<void> _fetchFeeds() async {
    if (!mounted) return;
    setState(() => _isFeedsLoading = true);
    try {
      final client = SupabaseService.instance.client;
      final staffResponse = await client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
          .eq('is_sold', false)
          .eq('is_staff_pick', true)
          .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}')
          .order('created_at', ascending: false)
          .limit(10);
      
      if (mounted) {
        setState(() {
          _staffPicks = List<Map<String, dynamic>>.from(staffResponse);
          _isFeedsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isFeedsLoading = false);
      }
    }
  }

  Future<void> _fetchListings() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = SupabaseService.instance.client;
      
      // Fetch only unsold and unlocked listings (using UTC timestamp checking)
      var query = client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url), favorites(count)')
          .eq('is_sold', false)
          .or('locked_until.is.null,locked_until.lt.${DateTime.now().toUtc().toIso8601String()}');

      if (_selectedMediaType != 'All') {
        query = query.eq('media_type', _selectedMediaType);
      }

      final response = await query.order('created_at', ascending: false);
      
      await _fetchFavorites();
      await _fetchFeeds();

      if (mounted) {
        setState(() {
          _listings = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load listings: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.zap, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
            const Text('Browse', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.heart, size: 24),
            onPressed: () {
              Navigator.pushNamed(context, '/likes');
            },
          ),
          IconButton(
            icon: const Icon(LucideIcons.bell, size: 24),
            onPressed: () {
              Navigator.pushNamed(context, '/notifications');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          // Main Feed Grid / Loading / Error / Homepage (Layer 1 - Bottom)
          Positioned.fill(
            child: _isLoading || _isFeedsLoading
                ? SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(0, 84, 0, 110),
                    child: Shimmer.fromColors(
                      baseColor: isDark ? Colors.white10 : Colors.grey[300]!,
                      highlightColor: isDark ? Colors.white24 : Colors.grey[100]!,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Staff Picks Header Skeleton
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Container(width: 20, height: 20, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                                const SizedBox(width: 8),
                                Container(width: 120, height: 20, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Horizontal List Skeleton
                          SizedBox(
                            height: 280,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: 3,
                              itemBuilder: (_, index) => Container(
                                width: 170,
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                child: _buildSkeletonCard(isDark),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          // Fresh Arrivals Header Skeleton
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Container(width: 20, height: 20, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                                const SizedBox(width: 8),
                                Container(width: 140, height: 20, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Grid Skeleton
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 0.62,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                            itemCount: 4,
                            itemBuilder: (context, index) => _buildSkeletonCard(isDark),
                          ),
                        ],
                      ),
                    ),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(_errorMessage!, textAlign: TextAlign.center),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchListings,
                        child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(0, 84, 0, 110),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Staff Picks (horizontal feed)
                                if (_staffPicks.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Row(
                                      children: [
                                        const Icon(LucideIcons.star, size: 20, color: Colors.amber),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'STAFF PICKS',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 280,
                                    child: ListView.builder(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      itemCount: _staffPicks.length,
                                      itemBuilder: (context, index) {
                                        final l = _staffPicks[index];
                                        return Container(
                                          width: 170,
                                          margin: const EdgeInsets.symmetric(horizontal: 4),
                                          child: _buildListingCard(l, isDark, isIOS, heroTagPrefix: 'staff_pick'),
                                        ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                ],

                                // Just Dropped (horizontal feed)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    children: [
                                      Icon(LucideIcons.disc, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'FRESH ARRIVALS',
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _listings.isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.only(top: 24.0, bottom: 24.0),
                                        child: EmptyStateView(
                                          title: 'No new drops yet',
                                          message: 'Check back later or adjust your filters.',
                                        ),
                                      )
                                    : GridView.builder(
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          childAspectRatio: 0.62,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                        ),
                                        itemCount: _listings.length,
                                        itemBuilder: (context, index) {
                                          final l = _listings[index];
                                          return _buildListingCard(l, isDark, isIOS, heroTagPrefix: 'just_dropped')
                                              .animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
                                        },
                                      ),
                              ],
                            ),
                          ),
                      ),
          ),

          // Floating Category Toggle Panel (Layer 2 - Top)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.transparent, // transparent outer background
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    // Premium Animated Pill Toggle
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
                                width: 1.0,
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final itemWidth = constraints.maxWidth / 3;
                                final types = const ['All', 'CD', 'Vinyl'];
                                final selectedIndex = types.indexOf(_selectedMediaType);
                                final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;

                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onHorizontalDragDown: (_) {
                                    setState(() => _isPillPressed = true);
                                  },
                                  onHorizontalDragStart: (_) {
                                    setState(() => _isPillPressed = true);
                                  },
                                  onHorizontalDragUpdate: (details) {
                                    final index = (details.localPosition.dx / itemWidth).floor().clamp(0, 2);
                                    if (_selectedMediaType != types[index]) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedMediaType = types[index]);
                                      _fetchListings();
                                    }
                                  },
                                  onHorizontalDragEnd: (_) {
                                    setState(() => _isPillPressed = false);
                                  },
                                  onHorizontalDragCancel: () {
                                    setState(() => _isPillPressed = false);
                                  },
                                  child: Stack(
                                    children: [
                                      // Sliding indicator
                                      AnimatedPositioned(
                                        duration: const Duration(milliseconds: 300),
                                        curve: Curves.easeOutCubic,
                                        left: selectedIndex * itemWidth,
                                        top: 0,
                                        bottom: 0,
                                        width: itemWidth,
                                        child: AnimatedScale(
                                          scale: _isPillPressed ? 0.90 : 1.0,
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
                                                )
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Text items
                                      Row(
                                        children: types.map((type) {
                                          final isSelected = _selectedMediaType == type;
                                          return Expanded(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTapDown: (_) {
                                                setState(() => _isPillPressed = true);
                                              },
                                              onTapUp: (_) {
                                                setState(() => _isPillPressed = false);
                                              },
                                              onTapCancel: () {
                                                setState(() => _isPillPressed = false);
                                              },
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                setState(() => _selectedMediaType = type);
                                                _fetchListings();
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(vertical: 10),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  type == 'All' ? 'All' : '${type}s',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                                    color: isSelected ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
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
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListingCard(Map<String, dynamic> l, bool isDark, bool isIOS, {String? heroTagPrefix}) {
    final double price = (l['price_cents'] as int) / 100;
    final imageList = l['image_urls'] as List?;
    String? rawCoverUrl;
    if (imageList != null && imageList.isNotEmpty && imageList.first.toString().trim().isNotEmpty) {
      rawCoverUrl = imageList.first.toString();
    } else {
      rawCoverUrl = l['cover_art_url'] as String?;
    }
    final coverUrl = (rawCoverUrl != null && rawCoverUrl.trim().isNotEmpty) ? SupabaseService.instance.getImageUrl(rawCoverUrl) : null;
    final title = l['title'] as String? ?? '';
    final artist = l['artist'] as String? ?? '';
    final mediaType = l['media_type'] as String? ?? 'CD';
    String grade = l['condition_grade'] as String? ?? 'VG+';
    if (grade.contains('(') && grade.contains(')')) {
      grade = grade.split('(').last.replaceAll(')', '').trim();
    }
    final gradingMethod = l['grading_method'] as String?;
    final doesSkip = l['does_skip'] as bool?;
    
    final profiles = l['profiles'] as Map?;
    final sellerName = profiles != null ? (profiles['username'] as String? ?? 'seller') : 'seller';
    
    final listingId = l['id'] as String;
    final isFavorited = _favoritedIds.contains(listingId);
    
    int favoriteCount = 0;
    final favoritesData = l['favorites'];
    if (favoritesData != null && favoritesData is List && favoritesData.isNotEmpty) {
      favoriteCount = favoritesData[0]['count'] as int? ?? 0;
    }
    if (isFavorited && favoriteCount == 0) favoriteCount = 1;

    final Map<String, String> imageHeaders = SupabaseService.instance.authHeaders;

    final String heroTag = heroTagPrefix != null ? '${heroTagPrefix}_${l['id']}' : 'cover_${l['id']}';

    return InteractiveCard(
      onTap: () async {
        await Navigator.push(
          context,
          isIOS
              ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: heroTag))
              : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: heroTag)),
        );
        _fetchFavorites();
      },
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
                          child: Image.network(
                            coverUrl,
                            headers: imageHeaders,
                            fit: BoxFit.cover,
                            errorBuilder: (context, err, stack) => Container(
                              color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                              child: const Icon(LucideIcons.disc, size: 48),
                            ),
                          ),
                        )
                      : Container(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                          child: const Icon(LucideIcons.disc, size: 48),
                        ),
                  
                  Positioned(
                    top: 8,
                    right: 8,
                    child: InteractiveCard(
                      scaleDownTo: 0.85,
                      onTap: () => _toggleFavorite(listingId),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isFavorited ? Icons.favorite : Icons.favorite_border,
                              color: isFavorited ? Colors.redAccent : Colors.white,
                              size: 14,
                            ),
                            if (favoriteCount > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '$favoriteCount',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ]
                          ],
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
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildMicroBadge(grade, isDark, primary: true),
                        if (gradingMethod == 'Visual Grade Only' || (gradingMethod == 'Play-Tested' && doesSkip == null)) ...[
                          const SizedBox(width: 4),
                          _buildMicroBadge(gradingMethod == 'Play-Tested' ? 'Play-Tested' : 'Visual Grade', isDark, primary: false),
                        ],
                        if (doesSkip != null) ...[
                          const SizedBox(width: 4),
                          _buildMicroBadge(doesSkip ? 'Skips' : 'No Skips', isDark, color: doesSkip ? Colors.redAccent : Colors.green),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '₱${price.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: isDark ? AppColors.darkPrimary : AppColors.primary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '@$sellerName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 9, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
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
    );
  }

  Widget _buildMicroBadge(String text, bool isDark, {bool primary = false, Color? color, bool solid = false}) {
    Color bgColor = primary 
      ? (isDark ? AppColors.darkPrimary.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.1))
      : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05));
    Color textColor = color ?? (primary 
      ? (isDark ? AppColors.darkPrimary : AppColors.primary)
      : (isDark ? Colors.grey.shade300 : Colors.grey.shade800));

    if (solid) {
      bgColor = isDark ? Colors.black.withValues(alpha: 0.7) : Colors.black.withValues(alpha: 0.85);
      textColor = Colors.white;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: (primary && !solid) ? Border.all(color: textColor.withValues(alpha: 0.5), width: 0.5) : null,
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  Widget _buildSkeletonCard(bool isDark) {
    return Card(
      elevation: 0,
      color: Colors.transparent, // Must be transparent so the whole card doesn't shimmer as one block
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              color: Colors.white,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 16, width: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
                const SizedBox(height: 6),
                Container(height: 12, width: 80, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
