import 'dart:io' show Platform;
import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:shimmer/shimmer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/item_details_screen.dart';
import 'package:tugtog/widgets/empty_state_view.dart';
import 'package:tugtog/widgets/listing_card.dart';
import 'package:tugtog/widgets/media_type_selector.dart';
import 'package:tugtog/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/widgets/app_snackbar.dart';
import 'package:tugtog/widgets/notification_bell.dart';
import 'package:tugtog/utils/device_performance.dart';
import 'package:tugtog/services/feed_cache_service.dart';
import 'package:tugtog/screens/favorites_screen.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen>
    with AutomaticKeepAliveClientMixin {
  String _selectedMediaType = 'All'; // 'All', 'CD', 'Vinyl'
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _staffPicks = [];
  Set<String> _favoritedIds = {};

  // Pagination & Loading States
  bool _isLoading = true;
  bool _isFeedsLoading = true;
  bool _isLoadMoreRunning = false;
  String? _errorMessage;
  int _page = 0;
  final int _pageSize = 20;
  bool _hasMore = true;

  final ScrollController _scrollController = ScrollController();

  StreamSubscription<Map<String, dynamic>>? _listingUpdatesSubscription;
  StreamSubscription<int>? _navigationSubscription;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
    _loadCachedFeed();
    _fetchListings(isRefresh: true);
    _setupListingUpdatesSubscription();
    _setupNavigationSubscription();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _listingUpdatesSubscription?.cancel();
    _navigationSubscription?.cancel();
    super.dispose();
  }

  void _setupNavigationSubscription() {
    _navigationSubscription = SupabaseService.instance.navigationTabTaps.listen(
      (index) {
        if (index == 0 && mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            0.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      },
    );
  }

  void _setupListingUpdatesSubscription() {
    _listingUpdatesSubscription = SupabaseService.instance.listingUpdates
        .listen((update) {
          if (!mounted) return;
          final listingId = update['id'] as String?;
          if (listingId == null) return;

          bool didChange = false;

          void updateInList(List<Map<String, dynamic>> list) {
            for (var i = 0; i < list.length; i++) {
              if (list[i]['id'] == listingId) {
                final copy = Map<String, dynamic>.from(list[i]);

                update.forEach((key, value) {
                  if (key != 'id' && key != 'is_favorited') {
                    copy[key] = value;
                  }
                });

                if (update.containsKey('is_favorited') &&
                    !update.containsKey('favorite_count')) {
                  final isFavorited = update['is_favorited'] as bool;
                  final wasFavorited = _favoritedIds.contains(listingId);
                  if (isFavorited != wasFavorited) {
                    final currentCount = copy['favorite_count'] as int? ?? 0;
                    copy['favorite_count'] = isFavorited
                        ? currentCount + 1
                        : (currentCount - 1).clamp(0, double.infinity).toInt();
                  }
                }

                list[i] = copy;
                didChange = true;
              }
            }
          }

          updateInList(_listings);
          updateInList(_staffPicks);

          if (update.containsKey('is_favorited')) {
            final isFavorited = update['is_favorited'] as bool;
            final wasFavorited = _favoritedIds.contains(listingId);
            if (isFavorited != wasFavorited) {
              if (isFavorited) {
                _favoritedIds.add(listingId);
              } else {
                _favoritedIds.remove(listingId);
              }
              didChange = true;
            }
          }

          if (didChange) {
            setState(() {});
          }
        });
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;

    // Load next page when reaching 85% of scroll limits
    if (currentScroll >= maxScroll * 0.85) {
      _loadMore();
    }
  }

  /// Load initial cached data from Hive for instant (0ms) app startup
  void _loadCachedFeed() {
    try {
      final cachedListings = FeedCacheService.instance.getCachedListings();
      final cachedStaffPicks = FeedCacheService.instance.getCachedStaffPicks();
      if (cachedListings.isNotEmpty || cachedStaffPicks.isNotEmpty) {
        setState(() {
          _listings = cachedListings;
          _staffPicks = cachedStaffPicks;
          _isLoading = false;
          _isFeedsLoading = false;
        });
      }
    } catch (_) {
      // Fallback silently if cache is uninitialized or empty
    }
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
          _favoritedIds = List<Map<String, dynamic>>.from(
            response,
          ).map((item) => item['listing_id'] as String).toSet();
        });
      }
    } catch (_) {
      // Fail silently
    }
  }

  Future<void> _toggleFavorite(String listingId, String? sellerId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _fetchFavorites();
        },
      );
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
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
        for (var l in _staffPicks) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
          }
        }
      } else {
        _favoritedIds.add(listingId);
        for (var l in _listings) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        }
        for (var l in _staffPicks) {
          if (l['id'] == listingId) {
            l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
          }
        }
      }
    });

    SupabaseService.instance.notifyListingUpdated({
      'id': listingId,
      'is_favorited': !isAlreadyFavorited,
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
      if (!isAlreadyFavorited &&
          (e.toString().contains('23505') ||
              e.toString().contains('unique constraint'))) {
        if (mounted) {
          setState(() {
            _favoritedIds.add(listingId);
          });
        }
        SupabaseService.instance.notifyListingUpdated({
          'id': listingId,
          'is_favorited': true,
        });
        return;
      }
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
            }
          }
          for (var l in _staffPicks) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) + 1;
            }
          }
        } else {
          _favoritedIds.remove(listingId);
          for (var l in _listings) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
            }
          }
          for (var l in _staffPicks) {
            if (l['id'] == listingId) {
              l['favorite_count'] = (l['favorite_count'] as int? ?? 0) - 1;
            }
          }
        }
      });
      SupabaseService.instance.notifyListingUpdated({
        'id': listingId,
        'is_favorited': isAlreadyFavorited,
      });
      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Failed to update favorite: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _fetchFeeds() async {
    if (!mounted) return;
    setState(() => _isFeedsLoading = true);
    try {
      final client = SupabaseService.instance.client;
      final thirtyDaysAgoIso = DateTime.now()
          .subtract(const Duration(days: 30))
          .toUtc()
          .toIso8601String();
      final staffResponse = await client
          .from('listings')
          .select('*, profiles!inner(username, avatar_url, last_seen_at)')
          .eq('is_sold', false)
          .eq('is_staff_pick', true)
          .gte('profiles.last_seen_at', thirtyDaysAgoIso)
          .order('created_at', ascending: false)
          .limit(10);

      final castedResponse = List<Map<String, dynamic>>.from(staffResponse);

      // Cache staff picks locally
      await FeedCacheService.instance.cacheStaffPicks(castedResponse);

      if (mounted) {
        setState(() {
          _staffPicks = castedResponse;
          _isFeedsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isFeedsLoading = false);
      }
    }
  }

  Future<void> _fetchListings({bool isRefresh = false}) async {
    if (!mounted) return;

    if (isRefresh) {
      setState(() {
        _page = 0;
        _hasMore = true;
        _isLoading =
            _listings.isEmpty; // Only show main shimmer on fresh cold opens
        _errorMessage = null;
      });
    } else {
      if (_isLoadMoreRunning || !_hasMore) return;
      setState(() {
        _isLoadMoreRunning = true;
      });
    }

    try {
      final client = SupabaseService.instance.client;
      final int startRange = _page * _pageSize;
      final int endRange = startRange + _pageSize - 1;

      final response = await client
          .rpc<List<dynamic>>(
            'get_personalized_feed',
            params: {'filter_media_type': _selectedMediaType},
          )
          .select('*, profiles!inner(username, avatar_url, last_seen_at)')
          .range(startRange, endRange);

      final fetchedListings = List<Map<String, dynamic>>.from(response);

      if (isRefresh) {
        await _fetchFavorites();
        await _fetchFeeds();
        // Update local cache with first page of listings
        await FeedCacheService.instance.cacheListings(fetchedListings);
      }

      if (mounted) {
        setState(() {
          if (isRefresh) {
            _listings = fetchedListings;
            _isLoading = false;
          } else {
            _listings.addAll(fetchedListings);
            _isLoadMoreRunning = false;
          }
          _page++;
          if (fetchedListings.length < _pageSize) {
            _hasMore = false;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (isRefresh) {
            _errorMessage = 'Failed to load listings: ${e.toString()}';
            _isLoading = false;
          } else {
            _isLoadMoreRunning = false;
          }
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading || _isLoadMoreRunning || !_hasMore) return;
    await _fetchListings(isRefresh: false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;

    // Only display full-page skeletons on fresh load with empty lists
    final showInitialShimmer =
        (_isLoading || _isFeedsLoading) && _listings.isEmpty;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Browse',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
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
                      ? CupertinoPageRoute<void>(
                          builder: (context) => const FavoritesScreen(),
                        )
                      : MaterialPageRoute<void>(
                          builder: (context) => const FavoritesScreen(),
                        ),
                );
              }
            },
          ),
          const NotificationBell(),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _fetchListings(isRefresh: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. MediaTypeSelector Filter
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: MediaTypeSelector(
                  selectedType: _selectedMediaType,
                  onChanged: (val) {
                    setState(() => _selectedMediaType = val);
                    _fetchListings(isRefresh: true);
                  },
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // 2. Loading / Skeleton State
            if (showInitialShimmer)
              SliverToBoxAdapter(
                child: Shimmer.fromColors(
                  baseColor: isDark ? Colors.white10 : Colors.grey[300]!,
                  highlightColor: isDark ? Colors.white24 : Colors.grey[100]!,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 120,
                              height: 20,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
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
                          itemCount: 3,
                          itemBuilder: (_, index) => Container(
                            width: 170,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            child: const ListingSkeletonCard(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 140,
                              height: 20,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 0.62,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                        itemCount: 4,
                        itemBuilder: (context, index) =>
                            const ListingSkeletonCard(),
                      ),
                    ],
                  ),
                ),
              )
            // 3. Error State
            else if (_errorMessage != null && _listings.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(_errorMessage!, textAlign: TextAlign.center),
                  ),
                ),
              )
            // 4. Feeds Content
            else ...[
              // Staff Picks Horizontal List
              if (_staffPicks.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.star,
                              size: 20,
                              color: Colors.amber,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'STAFF PICKS',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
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
                            final isFavorited = _favoritedIds.contains(
                              listingId,
                            );
                            final favoriteCount =
                                l['favorite_count'] as int? ?? 0;

                            final card = ListingCard(
                              listing: l,
                              heroTag: 'staff_pick_${l['id']}',
                              isFavorited: isFavorited,
                              favoriteCount: favoriteCount,
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  isIOS
                                      ? CupertinoPageRoute<void>(
                                          builder: (context) =>
                                              ItemDetailsScreen(
                                                listing: l,
                                                heroTag:
                                                    'staff_pick_${l['id']}',
                                              ),
                                        )
                                      : MaterialPageRoute<void>(
                                          builder: (context) =>
                                              ItemDetailsScreen(
                                                listing: l,
                                                heroTag:
                                                    'staff_pick_${l['id']}',
                                              ),
                                        ),
                                );
                                _fetchFavorites();
                              },
                              onFavoriteTap: () => _toggleFavorite(
                                listingId,
                                l['seller_id'] as String?,
                              ),
                            );

                            if (DevicePerformance.isLowPerformanceDevice) {
                              return Container(
                                width: 170,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: card,
                              );
                            }

                            return Container(
                                  width: 170,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: card,
                                )
                                .animate()
                                .fadeIn(duration: 200.ms)
                                .slideY(begin: 0.05);
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],

              // Personalized Feed Section Title
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.sparkles,
                        size: 20,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'FOR YOU',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),

              // Fresh Arrivals Grid (SliverGrid for lazy rendering / viewport recycling)
              if (_listings.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 48.0),
                    child: EmptyStateView(
                      title: 'Your feed is empty',
                      message:
                          'Try following some sellers or adjusting your filters.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.62,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final l = _listings[index];
                      final listingId = l['id'] as String;
                      final isFavorited = _favoritedIds.contains(listingId);
                      final favoriteCount = l['favorite_count'] as int? ?? 0;

                      final card = ListingCard(
                        listing: l,
                        heroTag: 'just_dropped_${l['id']}',
                        isFavorited: isFavorited,
                        favoriteCount: favoriteCount,
                        onTap: () async {
                          await Navigator.push(
                            context,
                            isIOS
                                ? CupertinoPageRoute<void>(
                                    builder: (context) => ItemDetailsScreen(
                                      listing: l,
                                      heroTag: 'just_dropped_${l['id']}',
                                    ),
                                  )
                                : MaterialPageRoute<void>(
                                    builder: (context) => ItemDetailsScreen(
                                      listing: l,
                                      heroTag: 'just_dropped_${l['id']}',
                                    ),
                                  ),
                          );
                          _fetchFavorites();
                        },
                        onFavoriteTap: () => _toggleFavorite(
                          listingId,
                          l['seller_id'] as String?,
                        ),
                      );

                      // Disable entrance animations for low performance devices or items beyond the first screen to save resources
                      if (DevicePerformance.isLowPerformanceDevice ||
                          index >= 10) {
                        return card;
                      }

                      return card
                          .animate()
                          .fadeIn(duration: 200.ms)
                          .slideY(begin: 0.05);
                    }, childCount: _listings.length),
                  ),
                ),

              // 5. Scroll Pagination Loading Spinner
              if (_isLoadMoreRunning)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32.0),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isDark ? AppColors.darkPrimary : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // Bottom padding spacing to account for floating frosted glass navigation bar
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ],
        ),
      ),
    );
  }
}
