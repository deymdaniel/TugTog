import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:shimmer/shimmer.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/item_details_screen.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/widgets/media_type_selector.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/widgets/app_snackbar.dart';
import 'package:tugtog/widgets/notification_bell.dart';
import 'notifications_screen.dart';
import 'favorites_screen.dart';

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

  Future<void> _toggleFavorite(String listingId, String? sellerId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(context, isSignUp: true);
      return;
    }

    if (sellerId != null && sellerId == user.id) {
      AppSnackBar.show(
        context,
        message: 'You cannot favorite your own listing.',
        isError: true,
      );
      return;
    }

    final isAlreadyFavorited = _favoritedIds.contains(listingId);
    final client = SupabaseService.instance.client;

    setState(() {
      if (isAlreadyFavorited) {
        _favoritedIds.remove(listingId);
        for (var l in _listings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
        }
        for (var l in _staffPicks) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _listings) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
        }
        for (var l in _staffPicks) {
          if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
        }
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
      if (!isAlreadyFavorited && (e.toString().contains('23505') || e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _favoritedIds.add(listingId);
          });
        }
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
          for (var l in _staffPicks) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        } else {
          _favoritedIds.remove(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
          for (var l in _staffPicks) {
            if (l['id'] == listingId) l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
      });
      if (mounted) {
        AppSnackBar.show(context, message: 'Failed to update favorite: $e', isError: true);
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
          .select('*, profiles:seller_id(username, avatar_url)')
          .eq('is_sold', false)
          .eq('is_staff_pick', true)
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
      
      // Fetch only unsold listings (reserved items stay visible for waitlist feature)
      var query = client
          .from('listings')
          .select('*, profiles:seller_id(username, avatar_url)')
          .eq('is_sold', false);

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
        title: const Text('Browse', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.heart, size: 24),
            onPressed: () {
              final user = SupabaseService.instance.client.auth.currentUser;
              if (user == null) {
                AuthBottomSheet.show(context, isSignUp: true);
              } else {
                Navigator.push(
                  context,
                  isIOS
                      ? CupertinoPageRoute(builder: (context) => const FavoritesScreen())
                      : MaterialPageRoute(builder: (context) => const FavoritesScreen()),
                );
              }
            },
          ),
          const NotificationBell(),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchListings,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: MediaTypeSelector(
                  selectedType: _selectedMediaType,
                  onChanged: (val) {
                    setState(() => _selectedMediaType = val);
                    _fetchListings();
                  },
                ),
              ),
              const SizedBox(height: 16),
              _isLoading || _isFeedsLoading
                  ? Shimmer.fromColors(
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
                                child: const ListingSkeletonCard(),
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
                            itemBuilder: (context, index) => const ListingSkeletonCard(),
                          ),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(_errorMessage!, textAlign: TextAlign.center),
                          ),
                        )
                      : Column(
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
                                    final listingId = l['id'] as String;
                                    final isFavorited = _favoritedIds.contains(listingId);
                                    
                                    int favoriteCount = l['favorite_count'] as int? ?? 0;

                                    return Container(
                                      width: 170,
                                      margin: const EdgeInsets.symmetric(horizontal: 4),
                                      child: ListingCard(
                                        listing: l,
                                        heroTag: 'staff_pick_${l['id']}',
                                        isFavorited: isFavorited,
                                        favoriteCount: favoriteCount,
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            isIOS
                                                ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'staff_pick_${l['id']}'))
                                                : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'staff_pick_${l['id']}')),
                                          );
                                          _fetchFavorites();
                                        },
                                        onFavoriteTap: () => _toggleFavorite(listingId, l['seller_id'] as String?),
                                      ),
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
                                      final listingId = l['id'] as String;
                                      final isFavorited = _favoritedIds.contains(listingId);
                                      
                                      int favoriteCount = l['favorite_count'] as int? ?? 0;

                                      return ListingCard(
                                        listing: l,
                                        heroTag: 'just_dropped_${l['id']}',
                                        isFavorited: isFavorited,
                                        favoriteCount: favoriteCount,
                                        onTap: () async {
                                          await Navigator.push(
                                            context,
                                            isIOS
                                                ? CupertinoPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'just_dropped_${l['id']}'))
                                                : MaterialPageRoute(builder: (context) => ItemDetailsScreen(listing: l, heroTag: 'just_dropped_${l['id']}')),
                                          );
                                          _fetchFavorites();
                                        },
                                        onFavoriteTap: () => _toggleFavorite(listingId, l['seller_id'] as String?),
                                      ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
                                    },
                                  ),
                          ],
                        ),
            ],
          ),
        ),
      ),
    );
  }}
