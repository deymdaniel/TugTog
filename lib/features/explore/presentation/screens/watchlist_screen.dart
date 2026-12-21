import 'dart:async';
import 'dart:io' show Platform;
// ignore: deprecated_member_use
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:tugtog/features/explore/domain/saved_search.dart';
import 'package:tugtog/core/services/supabase_service.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/shared/widgets/empty_state_view.dart';
import 'package:tugtog/shared/widgets/auth_bottom_sheet.dart';
import 'package:tugtog/shared/widgets/listing_card.dart';
import 'package:tugtog/shared/widgets/bottom_padding.dart';

class WatchlistScreen extends StatefulWidget {
  final List<SavedSearch> savedSearches;

  const WatchlistScreen({super.key, required this.savedSearches});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  List<Map<String, dynamic>> _listings = [];
  Set<String> _favoritedIds = {};
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription<Map<String, dynamic>>? _listingUpdatesSubscription;

  @override
  void initState() {
    super.initState();
    _fetchWatchlist();
    _setupListingUpdatesSubscription();
  }

  @override
  void dispose() {
    _listingUpdatesSubscription?.cancel();
    super.dispose();
  }

  void _setupListingUpdatesSubscription() {
    _listingUpdatesSubscription = SupabaseService.instance.listingUpdates
        .listen((update) {
          if (!mounted) return;
          final listingId = update['id'] as String?;
          if (listingId == null) return;

          bool didChange = false;

          for (var i = 0; i < _listings.length; i++) {
            if (_listings[i]['id'] == listingId) {
              final copy = Map<String, dynamic>.from(_listings[i]);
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
              _listings[i] = copy;
              didChange = true;
            }
          }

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

  Future<void> _fetchWatchlist() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final client = SupabaseService.instance.client;
    final user = client.auth.currentUser;

    if (user == null || widget.savedSearches.isEmpty) {
      setState(() {
        _listings = [];
        _isLoading = false;
      });
      return;
    }

    try {
      // 1. Fetch Favorites
      final favoritesResponse = await client
          .from('favorites')
          .select('listing_id')
          .eq('user_id', user.id);

      final tempFavorites = List<Map<String, dynamic>>.from(
        favoritesResponse,
      ).map((item) => item['listing_id'] as String).toSet();

      // 2. Fetch Saved Search listings concurrently
      final thirtyDaysAgoIso = DateTime.now()
          .subtract(const Duration(days: 30))
          .toUtc()
          .toIso8601String();

      final futures = widget.savedSearches.map((savedSearch) async {
        if (savedSearch.isGenre) {
          final response = await client
              .from('listings')
              .select('*, profiles!inner(username, avatar_url, last_seen_at)')
              .eq('is_sold', false)
              .contains('genre', [savedSearch.searchQuery])
              .gte('profiles.last_seen_at', thirtyDaysAgoIso)
              .order('created_at', ascending: false)
              .limit(30);
          return List<Map<String, dynamic>>.from(response);
        } else {
          final response = await client
              .rpc<List<dynamic>>(
                'search_listings',
                params: {
                  'search_query': savedSearch.searchQuery,
                  'include_sold': false,
                },
              )
              .select(
                '*, profiles:seller_id(username, avatar_url, last_seen_at)',
              )
              .limit(30);
          return List<Map<String, dynamic>>.from(response);
        }
      }).toList();

      final results = await Future.wait(futures);
      final List<Map<String, dynamic>> mergedListings = [];
      final Set<String> seenIds = {};

      for (var list in results) {
        for (var item in list) {
          final id = item['id'] as String;
          if (!seenIds.contains(id)) {
            seenIds.add(id);
            mergedListings.add(item);
          }
        }
      }

      // Sort combined list by created_at desc
      mergedListings.sort((a, b) {
        final aTime = DateTime.parse(a['created_at'] as String);
        final bTime = DateTime.parse(b['created_at'] as String);
        return bTime.compareTo(aTime);
      });

      if (mounted) {
        setState(() {
          _listings = mergedListings;
          _favoritedIds = tempFavorites;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load watchlist: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite(String listingId, String? sellerId) async {
    final user = SupabaseService.instance.client.auth.currentUser;
    if (user == null) {
      AuthBottomSheet.show(
        context,
        onSuccess: () {
          _fetchWatchlist();
        },
      );
      return;
    }

    if (sellerId != null && sellerId == user.id) {
      HapticsHelper.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot favorite your own listing.'),
          backgroundColor: Colors.redAccent,
        ),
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
      } else {
        _favoritedIds.add(listingId);
        for (var l in _listings) {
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
      // Rollback on failure
      setState(() {
        if (isAlreadyFavorited) {
          _favoritedIds.add(listingId);
          for (var l in _listings) {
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
        }
      });
      SupabaseService.instance.notifyListingUpdated({
        'id': listingId,
        'is_favorited': isAlreadyFavorited,
      });
    }
  }

  int _gridCrossAxisCount(double width) => width >= 900
      ? 4
      : width >= 600
      ? 3
      : 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isIOS = !kIsWeb && Platform.isIOS;
    final gridColumns = _gridCrossAxisCount(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            isIOS ? Icons.arrow_back_ios_new_rounded : Icons.arrow_back_rounded,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Your Watchlist',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () {
          HapticsHelper.medium();
          return _fetchWatchlist();
        },
        color: isDark ? AppColors.darkPrimary : AppColors.primary,
        child: _isLoading
            ? _buildShimmerLoader(isDark, gridColumns)
            : _errorMessage != null
            ? _buildErrorView()
            : _listings.isEmpty
            ? _buildEmptyState()
            : _buildGrid(isIOS, gridColumns),
      ),
    );
  }

  Widget _buildShimmerLoader(bool isDark, int gridColumns) {
    return Shimmer.fromColors(
      baseColor: isDark ? Colors.white10 : Colors.grey[300]!,
      highlightColor: isDark ? Colors.white24 : Colors.grey[100]!,
      child: GridView.builder(
        padding: const EdgeInsets.all(16).copyWith(
          bottom: BottomPadding.of(context),
        ),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: gridColumns,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.68,
        ),
        itemCount: 6,
        itemBuilder: (context, index) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.15),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: EmptyStateView(
            icon: LucideIcons.alertCircle,
            title: 'Could not load watchlist',
            message: _errorMessage!,
            buttonText: 'Try Again',
            onButtonPressed: _fetchWatchlist,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.15),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: EmptyStateView(
            title: 'No watchlisted items',
            message:
                'Create or update your saved searches in the Explore page to automatically populate your personalized watchlist.',
            icon: LucideIcons.eyeOff,
            buttonText: 'Back to Explore',
            onButtonPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }

  Widget _buildGrid(bool isIOS, int gridColumns) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80).copyWith(
        bottom: BottomPadding.of(context, minimum: 80),
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: gridColumns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.68,
      ),
      itemCount: _listings.length,
      itemBuilder: (context, index) {
        final listing = _listings[index];
        final listingId = listing['id'] as String;
        final isFavorited = _favoritedIds.contains(listingId);
        final favoriteCount = listing['favorite_count'] as int? ?? 0;

        return ListingCard(
          listing: listing,
          heroTag: 'watchlist_grid_cover_${listing['id']}',
          isFavorited: isFavorited,
          favoriteCount: favoriteCount,
          onTap: () async {
            await Navigator.pushNamed<void>(
              context,
              AppRoutes.itemDetails,
              arguments: ItemDetailsRouteArgs(
                listing: listing,
                heroTag: 'watchlist_grid_cover_${listing['id']}',
              ),
            );
            _fetchWatchlist();
          },
          onFavoriteTap: () =>
              _toggleFavorite(listingId, listing['seller_id'] as String?),
        );
      },
    );
  }
}
